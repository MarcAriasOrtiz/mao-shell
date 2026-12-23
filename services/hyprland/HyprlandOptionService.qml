pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "hyprlandOptionLogic.js" as Logic

// qmllint disable import

// Hyprland's settings from Settings (P5-031, hyprlandOptionLogic.js): the
// options, animations and curves of `hyprland` in the configuration, applied
// live with `hyprctl eval` at start, on every change and after a
// configuration reload, never by editing the user's files. Hyprland's own
// value of each option is read before mao-shell first sets it and kept in
// $XDG_RUNTIME_DIR/mao-shell/hyprland-<instance>.json; an option taken out of
// the configuration goes back to it. A reload brings Hyprland's own values
// back by itself, so they are read again.
//
//   status: "initializing", "ready" or "unavailable" (no usable hyprctl);
//   settings: what mao-shell sets ({ options, animations, curves });
//   own: { options: { <name>: { kind, value } }, animations, curves }:
//        Hyprland's own, for what mao-shell sets;
//   refused: names Hyprland or the checks refused; applyError: "" or what
//            failed ("lua": not a Lua configuration).
//
// IPC: `qs ipc call hyprlandOptions status` (JSON), `refresh`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property var settings: d.settings
    readonly property var own: d.state
    readonly property var refused: d.refused
    readonly property string applyError: d.applyError
    // MAO_SHELL_HYPRLAND_STATE replaces it in tests.
    readonly property string stateFile: Quickshell.env("MAO_SHELL_HYPRLAND_STATE") || `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/hyprland-${(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "none").replace(/[^A-Za-z0-9_]/g, "")}.json`

    // Applies the settings again.
    function refresh() {
        d.sync();
    }

    QtObject {
        id: d

        readonly property var settings: Logic.settingsFrom(ConfigService.values.hyprland)
        property string status: "initializing"
        property var state: Logic.parseState("")
        property var refused: []
        property string applyError: ""
        // "" or what the runner is doing: "kept", "read", "store", "apply".
        property string step: ""
        property bool again: false
        property bool started: false
        property var next: null

        onSettingsChanged: {
            if (d.settings.dropped > 0)
                console.warn(log, `${d.settings.dropped} Hyprland setting(s) not valid, left out`);
            if (d.started)
                d.sync();
        }

        function run(step: string, command: var) {
            d.step = step;
            runner.command = command;
            if (!runner.run()) {
                d.status = "unavailable";
                d.finish("could not run hyprctl");
            }
        }

        function sync() {
            if (d.step !== "") {
                d.again = true;
                return;
            }
            const unread = Logic.unread(d.settings, d.state);
            const animations = d.state.animations === null && (d.settings.animations.length > 0 || d.settings.curves.length > 0);
            if (unread.length > 0 || animations)
                d.run("read", Logic.readCommand(unread));
            else
                d.apply();
        }

        // The own values are written before anything is changed, so a
        // stopped shell never takes mao-shell's values for Hyprland's.
        function apply() {
            d.next = Logic.plan(d.settings, d.state);
            if (d.next.command === null) {
                d.status = "ready";
                d.finish("");
                return;
            }
            d.state = d.next.state;
            d.run("store", Logic.storeCommand(root.stateFile, d.state));
        }

        function finish(error: string) {
            if (error !== "" && error !== d.applyError)
                console.warn(log, `Hyprland settings: ${error}`);
            d.applyError = error;
            d.step = "";
            if (d.again) {
                d.again = false;
                d.sync();
            }
        }
    }

    CommandRunner {
        id: runner

        label: "hyprland settings"
        timeoutMs: 10000

        onFinished: result => {
            const ok = result.outcome === "ok";
            switch (d.step) {
            case "kept":
                d.state = Logic.parseState(result.stdout);
                d.started = true;
                d.step = "";
                d.sync();
                return;
            case "read": {
                const read = ok ? Logic.parseRead(result.stdout) : null;
                if (read === null) {
                    d.status = "unavailable";
                    d.finish("Hyprland did not answer");
                    return;
                }
                // A reload meanwhile: these may be mao-shell's values.
                if (d.again) {
                    d.finish("");
                    return;
                }
                d.state = Object.assign({}, d.state, { options: Object.assign({}, d.state.options, read.options) },
                    d.state.animations === null ? { animations: read.animations, curves: read.curves } : {});
                d.step = "";
                d.apply();
                return;
            }
            case "store":
                if (!ok) {
                    d.finish("could not keep Hyprland's own values, nothing changed");
                    return;
                }
                d.run("apply", d.next.command);
                return;
            case "apply": {
                if (!ok) {
                    d.status = "unavailable";
                    d.finish(`hyprctl ${result.outcome}`);
                    return;
                }
                const answer = Logic.evalResult(result.stdout);
                d.status = "ready";
                d.refused = d.next.wrong.concat(answer.refused);
                if (d.refused.length > 0)
                    console.warn(log, `refused: ${d.refused.join(", ")}`);
                else if (answer.ok)
                    console.info(log, `${d.settings.options.length} option(s) and ${d.settings.animations.length} animation(s) applied`);
                d.finish(answer.ok || answer.refused.length > 0 ? "" : "lua");
                return;
            }
            }
        }
    }

    Connections {
        target: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== "" ? Hyprland : null

        function onRawEvent(event) {
            if (event.name === "configreloaded" && d.started) {
                d.state = Logic.parseState("");
                d.sync();
            }
        }
    }

    Component.onCompleted: d.run("kept", ["sh", "-c", 'cat -- "$1" 2>/dev/null; true', "sh", root.stateFile])

    LoggingCategory {
        id: log

        name: "mao.services.hyprlandoptions"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "hyprlandOptions"

        function status(): string {
            return JSON.stringify({ status: root.status, options: root.settings.options.length, animations: root.settings.animations.length,
                own: root.own.options, refused: root.refused, applyError: root.applyError });
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }
    }
}
