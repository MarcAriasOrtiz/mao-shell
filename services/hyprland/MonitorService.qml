pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "monitorLogic.js" as Logic

// qmllint disable import

// Displays from Settings (P5-031, monitorLogic.js): the connected monitors
// with the modes they offer, and changes of mode, scale, position and
// rotation, applied live with `hyprctl eval`, never by editing the user's
// files.
//
//   status: "initializing", "ready" or "unavailable" (no usable hyprctl);
//   monitors: monitorLogic.parseMonitors;
//   trial: null, or { key, setting, phase, secondsLeft }: a change waiting
//     to be kept; phase "starting", "waiting" or "ending" (the old values
//     are back, the monitors are being read);
//   error: "" or why the last change failed.
//
// tryChange(key, change) puts a change on trial: without keep() the old
// values come back after 15 seconds, by a process outside the shell, so also
// if mao-shell stops. keep() writes it to `displays.monitors`; goBack() ends
// the trial now. Kept settings are applied at start, when their monitor
// connects and after a configuration reload (which drops them); nothing is
// applied for a monitor without one. forget(key) drops the kept setting and
// puts back what the monitor had before mao-shell changed it (kept per
// Hyprland instance in $XDG_RUNTIME_DIR/mao-shell/monitors-<instance>.json).
//
// IPC: `qs ipc call displays status` (JSON), `list` (JSON), `refresh`,
// `tryChange <key> <json change>`, `keep`, `goBack`, `forget <key>`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property var monitors: d.monitors
    readonly property var trial: d.trial === null ? null : ({ key: d.trial.setting.key, setting: d.trial.setting, phase: d.trial.phase, secondsLeft: d.secondsLeft })
    readonly property string error: d.error
    // The kept settings (monitorLogic.checkSetting).
    readonly property var kept: d.checked.settings
    readonly property int trialSeconds: d.trialSeconds
    // MAO_SHELL_MONITORS_STATE replaces it in tests.
    readonly property string stateFile: Quickshell.env("MAO_SHELL_MONITORS_STATE") || `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/monitors-${(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "none").replace(/[^A-Za-z0-9_]/g, "")}.json`

    // Reads the monitors again.
    function refresh() {
        d.read();
    }

    // Puts `change` (any of mode, scale, x, y, transform) of the monitor
    // `key` on trial. Returns "" or why not.
    function tryChange(key: string, change: var): string {
        if (d.status !== "ready")
            return "unavailable";
        if (d.trial !== null || d.step !== "")
            return "busy";
        const monitor = d.monitors.find(m => m.key === key);
        if (!monitor)
            return "unknown monitor";
        const next = Logic.changed(monitor, change);
        if (next.error !== "")
            return next.error;
        if (Logic.matches(monitor, next.setting))
            return "nothing to change";
        const old = Logic.settingOf(monitor);
        if (old === null)
            return "mode";
        d.error = "";
        d.trial = { setting: next.setting, old: old, token: `${root.stateFile}.trial-${Date.now().toString(36)}`, phase: "starting" };
        d.secondsLeft = d.trialSeconds;
        d.endsAt = Date.now() + d.trialSeconds * 1000;
        countdown.restart();
        if (!d.run("trial", ["sh", "-c", Logic.TRIAL_SCRIPT, "sh", d.trial.token, String(d.trialSeconds), Logic.lua([next.setting]), Logic.lua([old])])) {
            d.endTrial();
            return "unavailable";
        }
        console.info(log, `on trial: ${JSON.stringify(next.setting)}`);
        return "";
    }

    // Keeps the change on trial. Returns "" or why not.
    function keep(): string {
        if (d.trial === null || d.trial.phase !== "waiting" || d.step !== "")
            return "nothing to keep";
        return d.run("keep", ["sh", "-c", Logic.KEEP_SCRIPT, "sh", d.trial.token]) ? "" : "unavailable";
    }

    // Ends the trial now, with the old values back.
    function goBack(): string {
        if (d.trial === null || d.trial.phase === "ending")
            return "nothing on trial";
        if (d.step !== "") {
            d.backWanted = true;
            return "";
        }
        return d.back() ? "" : "unavailable";
    }

    // Drops the kept setting of `key`; the monitor goes back to what it had.
    function forget(key: string): string {
        if (d.trial !== null || d.step !== "")
            return "busy";
        if (!d.checked.settings.some(s => s.key === key))
            return "nothing kept";
        const error = ConfigService.set("displays.monitors", d.checked.settings.filter(s => s.key !== key));
        if (error !== "")
            return error;
        const old = Logic.pending(d.monitors, d.originals.filter(s => s.key === key));
        if (old.length > 0)
            d.run("apply", ["hyprctl", "eval", Logic.lua(old)]);
        return "";
    }

    QtObject {
        id: d

        readonly property var checked: Logic.settingsFrom(ConfigService.values.displays?.monitors)
        // Shorter in tests.
        readonly property int trialSeconds: {
            const n = Number(Quickshell.env("MAO_SHELL_MONITOR_TRIAL_SECONDS") || 0);
            return Number.isInteger(n) && n >= 1 && n <= 60 ? n : Logic.TRIAL_SECONDS;
        }
        property string status: "initializing"
        property string error: ""
        property var monitors: []
        property var trial: null
        property int secondsLeft: 0
        property real endsAt: 0
        // "" or what the runner is doing: "originals", "trial", "keep",
        // "back", "apply", "store".
        property string step: ""
        property bool backWanted: false
        property bool started: false
        property bool readAgain: false
        property var originals: []
        // key -> when it was applied lately, so a monitor that keeps
        // dropping out or refusing its setting is not driven in a loop.
        property var attempts: ({})

        onCheckedChanged: {
            if (d.checked.dropped > 0)
                console.warn(log, `${d.checked.dropped} display setting(s) not valid, left out`);
            d.applyKept();
        }

        function run(step: string, command: var): bool {
            if (d.step !== "")
                return false;
            d.step = step;
            runner.command = command;
            if (runner.run())
                return true;
            d.step = "";
            return false;
        }

        function read() {
            if (reader.running)
                d.readAgain = true;
            else
                reader.run();
        }

        // The old values are back: the trial is over once the monitors have
        // been read, so the next change starts from what they really have.
        function ending() {
            countdown.stop();
            d.backWanted = false;
            d.trial = Object.assign({}, d.trial, { phase: "ending" });
            settle.restart();
        }

        function endTrial() {
            countdown.stop();
            d.trial = null;
            d.backWanted = false;
            d.secondsLeft = 0;
        }

        function back(): bool {
            d.backWanted = false;
            return d.run("back", ["sh", "-c", Logic.BACK_SCRIPT, "sh", d.trial.token, Logic.lua([d.trial.old])]);
        }

        // Applies the kept settings the connected monitors do not have.
        function applyKept() {
            if (!d.started || d.status !== "ready" || d.trial !== null || d.step !== "")
                return;
            const now = Date.now();
            const next = Logic.pending(d.monitors, d.checked.settings).filter(s => (d.attempts[s.key] ?? []).filter(t => now - t < 60000).length < 3);
            if (next.length === 0)
                return;
            const attempts = Object.assign({}, d.attempts);
            for (const s of next)
                attempts[s.key] = (attempts[s.key] ?? []).filter(t => now - t < 60000).concat([now]);
            d.attempts = attempts;
            console.info(log, `applying ${next.length} kept display setting(s)`);
            d.run("apply", ["hyprctl", "eval", Logic.lua(next)]);
        }

        // The monitors were read: what they had before any change is kept
        // once, then the kept settings are applied.
        function monitorsRead(list: var) {
            d.monitors = list;
            d.status = "ready";
            if (d.trial !== null) {
                if (d.trial.phase === "starting" && d.step === "")
                    d.trial = Object.assign({}, d.trial, { phase: "waiting" });
                if (d.trial.phase !== "ending")
                    return;
                d.endTrial();
            }
            const originals = Logic.withOriginals(d.originals, list);
            if (d.started && d.step === "" && originals.length !== d.originals.length) {
                d.originals = originals;
                d.run("store", ["sh", "-c", 'umask 077; mkdir -p "${1%/*}" && printf "%s" "$2" > "$1"', "sh", root.stateFile, JSON.stringify(originals)]);
                return;
            }
            d.applyKept();
        }
    }

    CommandRunner {
        id: reader

        label: "monitors"
        command: ["hyprctl", "-j", "monitors", "all"]
        timeoutMs: 5000

        onFinished: result => {
            const list = result.outcome === "ok" ? Logic.parseMonitors(result.stdout) : null;
            // Asked again meanwhile: this one may be from before a change.
            if (list !== null && !d.readAgain)
                d.monitorsRead(list);
            else if (list === null && d.status === "initializing")
                d.status = "unavailable";
            // Hyprland does not answer: the trial is over all the same.
            if (list === null && d.trial?.phase === "ending")
                d.endTrial();
            if (d.readAgain) {
                d.readAgain = false;
                reader.run();
            }
        }
    }

    CommandRunner {
        id: runner

        label: "displays"
        timeoutMs: 8000

        onFinished: result => {
            const step = d.step;
            const ok = result.outcome === "ok";
            d.step = "";
            switch (step) {
            case "originals":
                d.originals = Logic.parseOriginals(result.stdout);
                d.started = true;
                break;
            case "trial":
                if (d.trial !== null && (!ok || !Logic.evalWorked(result.stdout))) {
                    d.error = "not applied";
                    console.warn(log, "the change was not applied, putting the old values back");
                    d.back();
                    return;
                }
                break;
            case "keep":
                if (d.trial === null)
                    break;
                if (ok) {
                    // What the monitor has now, which is what the user saw.
                    const now = Logic.checkSetting(Logic.settingOf(d.monitors.find(m => m.key === d.trial.setting.key) ?? null)) ?? d.trial.setting;
                    d.endTrial();
                    d.error = ConfigService.set("displays.monitors", Logic.withSetting(d.checked.settings, now));
                    console.info(log, `kept: ${JSON.stringify(now)}`);
                } else {
                    d.error = "too late";
                    d.ending();
                    return;
                }
                break;
            case "back":
                console.info(log, "the old values are back");
                d.ending();
                return;
            case "apply":
                d.error = ok && Logic.evalWorked(result.stdout) ? "" : "not applied";
                if (d.error !== "")
                    console.warn(log, "display settings not applied");
                break;
            }
            if (d.backWanted && d.trial !== null) {
                d.back();
                return;
            }
            settle.restart();
        }
    }

    // The seconds left; the process outside the shell is what puts the old
    // values back, a moment before this gives the trial up for over.
    Timer {
        id: countdown

        interval: 250
        repeat: true
        onTriggered: {
            d.secondsLeft = Math.max(0, Math.ceil((d.endsAt - Date.now()) / 1000));
            if (Date.now() > d.endsAt + 1500 && d.step === "") {
                console.info(log, "not kept in time, the old values are back");
                d.ending();
            }
        }
    }

    // Reads the monitors once Hyprland has applied what was asked, and once
    // for the several events of one connection.
    Timer {
        id: settle

        interval: 400
        onTriggered: d.read()
    }

    Connections {
        target: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== "" ? Hyprland : null

        function onRawEvent(event) {
            if (!["monitoraddedv2", "monitorremovedv2", "configreloaded"].includes(event.name))
                return;
            // After a reload the monitors have Hyprland's own values.
            if (event.name === "configreloaded")
                d.originals = [];
            settle.restart();
        }
    }

    Component.onCompleted: {
        d.run("originals", ["sh", "-c", 'cat -- "$1" 2>/dev/null; true', "sh", root.stateFile]);
    }

    LoggingCategory {
        id: log

        name: "mao.services.displays"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "displays"

        function status(): string {
            return JSON.stringify({ status: root.status, monitors: root.monitors.length, kept: root.kept, trial: root.trial, error: root.error });
        }

        function list(): string {
            return JSON.stringify(root.monitors);
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }

        function tryChange(key: string, json: string): string {
            let change = null;
            try {
                change = JSON.parse(json);
            } catch (e) {
                return "invalid JSON";
            }
            return root.tryChange(key, change) || "ok";
        }

        function keep(): string {
            return root.keep() || "ok";
        }

        function goBack(): string {
            return root.goBack() || "ok";
        }

        function forget(key: string): string {
            return root.forget(key) || "ok";
        }
    }
}
