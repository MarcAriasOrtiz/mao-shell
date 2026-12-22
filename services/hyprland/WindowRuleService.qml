pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "windowRuleLogic.js" as Logic

// qmllint disable import

// Window rules of Hyprland from Settings (P5-016, COMPONENT_SPECS.md §8.5):
// `windowRules.rules` applied live with `hyprctl eval` (windowRuleLogic.js)
// at start, on every change and after a configuration reload, never by
// editing the user's files. Each change applies the rules under new names
// and turns the previous ones off; the names in use are kept in
// $XDG_RUNTIME_DIR/mao-shell/window-rules-<instance>.json, so a restarted
// shell turns off what the last one applied. A configuration reload drops
// every rule applied live, and they are applied again.
//
//   status: "initializing", "ready" or "unavailable" (no usable hyprctl);
//   rules: the valid rules; applied: how many are on in Hyprland;
//   applyError: "" or what failed ("lua": not a Lua configuration).
//
// IPC: `qs ipc call windowRules status` (JSON), `refresh`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property var rules: d.checked.rules
    readonly property int applied: d.names.length
    readonly property string applyError: d.applyError
    // MAO_SHELL_WINDOW_RULES_STATE replaces it in tests.
    readonly property string stateFile: Quickshell.env("MAO_SHELL_WINDOW_RULES_STATE") || `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/window-rules-${(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "none").replace(/[^A-Za-z0-9_]/g, "")}.json`

    // The rule names in the state file's text (a JSON list), [] when none.
    function keptNames(text: string): var {
        let kept = [];
        try {
            kept = JSON.parse(text || "[]");
        } catch (e) {
            return [];
        }
        return Array.isArray(kept) ? kept.filter(n => typeof n === "string" && /^mao-[A-Za-z0-9._-]+$/.test(n)) : [];
    }

    // Applies the rules again.
    function refresh() {
        d.sync();
    }

    QtObject {
        id: d

        readonly property var checked: Logic.rulesFrom(ConfigService.values.windowRules?.rules)
        property string status: "initializing"
        property string applyError: ""
        // Hyprland's names of the rules applied now.
        property var names: []
        // "" or the step running: "read", "apply", "keep".
        property string step: ""
        property bool resync: false
        property bool started: false
        property var pending: []

        onCheckedChanged: {
            if (d.checked.dropped > 0)
                console.warn(log, `${d.checked.dropped} window rule(s) not valid, left out`);
            if (d.started)
                d.sync();
        }

        function sync() {
            if (d.step !== "") {
                d.resync = true;
                return;
            }
            // d.checked, not root.rules: this runs from onCheckedChanged,
            // before root.rules follows.
            const next = Logic.applyCommand(d.checked.rules, Date.now().toString(36), d.names);
            if (next === null) {
                d.finish("");
                return;
            }
            d.pending = next.names;
            d.run("apply", next.command);
        }

        function run(step: string, command: var) {
            d.step = step;
            runner.command = command;
            if (!runner.run()) {
                d.status = "unavailable";
                d.finish("could not run hyprctl");
            }
        }

        function finish(error: string) {
            if (error !== "" && error !== d.applyError)
                console.warn(log, `window rules: ${error}`);
            d.applyError = error;
            if (d.status === "initializing")
                d.status = error === "" ? "ready" : "unavailable";
            d.step = "";
            if (d.resync) {
                d.resync = false;
                d.sync();
            }
        }
    }

    CommandRunner {
        id: runner

        label: "window rules"
        timeoutMs: 5000

        onFinished: result => {
            switch (d.step) {
            case "read":
                // The names the last shell applied, to turn them off.
                d.names = root.keptNames(result.stdout);
                d.started = true;
                d.step = "";
                d.sync();
                return;
            case "apply":
                if (result.outcome !== "ok" || !Logic.evalWorked(result.stdout)) {
                    d.status = result.outcome === "ok" ? "ready" : "unavailable";
                    d.finish(result.outcome === "ok" ? "lua" : `hyprctl ${result.outcome}`);
                    return;
                }
                d.names = d.pending;
                d.status = "ready";
                console.info(log, `${d.names.length} window rule(s) applied`);
                d.run("keep", ["sh", "-c", 'umask 077; mkdir -p "${1%/*}" && printf "%s" "$2" > "$1"', "sh", root.stateFile, JSON.stringify(d.names)]);
                return;
            case "keep":
                d.finish("");
                return;
            }
        }
    }

    // A configuration reload drops every rule applied live.
    Connections {
        target: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== "" ? Hyprland : null

        function onRawEvent(event) {
            if (event.name === "configreloaded" && d.started) {
                d.names = [];
                d.sync();
            }
        }
    }

    Component.onCompleted: d.run("read", ["sh", "-c", 'cat -- "$1" 2>/dev/null; true', "sh", root.stateFile])

    LoggingCategory {
        id: log

        name: "mao.services.windowrules"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "windowRules"

        function status(): string {
            return JSON.stringify({ status: root.status, rules: root.rules.length, applied: root.applied, names: d.names, applyError: root.applyError });
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }
    }
}
