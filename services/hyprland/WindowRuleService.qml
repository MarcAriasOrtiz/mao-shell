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
// Import (step 2): readUserRules() runs windowRuleReader.lua on a Lua file
// (importFile: the one chosen with chooseFile(), a zenity file dialog; at
// first the user's $XDG_CONFIG_HOME/hypr/hyprland.lua, or
// MAO_SHELL_HYPR_RULES_CONFIG) in a sandbox that only records the rules;
// nothing of it runs for real and no file is written. userRules: [{ rule,
// original, issues, importable }] (windowRuleLogic.parseUserRules);
// userStatus: "idle", "reading", "ready" or "unavailable" (no lua, no
// file); userErrors: the modules that failed. importRules(names) puts the
// chosen importable rules into windowRules.rules, replacing mao-shell's
// rules of the same name.
//
// IPC: `qs ipc call windowRules status` (JSON), `refresh`, `readUser`
// (starts reading), `userRules` (JSON), `importRules <json list of names>`,
// `readOpen` (starts reading), `openEffects` (JSON), `chooseFile` (opens
// the dialog), `importFile`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property var rules: d.checked.rules
    readonly property int applied: d.names.length
    readonly property string applyError: d.applyError
    // The open applications' effects: [{ class, opacity, blur }] (one window
    // of each class), read by readOpenEffects().
    readonly property var openEffects: d.openEffects
    readonly property var userRules: d.user.rules
    readonly property var userErrors: d.user.errors
    readonly property string userStatus: d.userStatus
    readonly property string userConfig: Quickshell.env("MAO_SHELL_HYPR_RULES_CONFIG")
        || `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/hypr/hyprland.lua`
    // The file read for the import: userConfig until one is chosen.
    readonly property string importFile: d.importFile || root.userConfig
    // "" or why the file dialog could not open ("missing": no zenity).
    readonly property string chooserError: d.chooserError
    // MAO_SHELL_WINDOW_RULES_STATE replaces it in tests.
    readonly property string stateFile: Quickshell.env("MAO_SHELL_WINDOW_RULES_STATE") || `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/window-rules-${(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "none").replace(/[^A-Za-z0-9_]/g, "")}.json`

    // Reads the user's own rules again (read only).
    function readUserRules() {
        if (reader.running)
            return;
        d.userStatus = "reading";
        if (!reader.run()) {
            d.userStatus = "unavailable";
            console.warn(log, "could not run lua to read the user's window rules");
        }
    }

    // Reads the opacity and blur of one window of each open application.
    function readOpenEffects() {
        if (!clients.running && !effects.running)
            clients.run();
    }

    // Opens a file dialog (zenity) for a Lua file; the chosen one is read.
    function chooseFile() {
        if (chooser.running)
            return;
        d.chooserError = "";
        chooser.command = ["zenity", "--file-selection", `--title=${TranslationService.tr("settings.windowRules.chooseTitle")}`,
            "--file-filter=Lua | *.lua", `--filename=${root.importFile.replace(/[^/]*$/, "")}`];
        if (!chooser.run())
            d.chooserError = "missing";
    }

    // Adds the user's rules with these names (rule.name) to windowRules.rules.
    // Returns "" or what failed.
    function importRules(names: var): string {
        const chosen = d.user.rules.filter(r => r.importable && (names ?? []).includes(r.rule.name)).map(r => r.rule);
        if (chosen.length === 0)
            return "nothing to import";
        const next = Logic.withImported(ConfigService.values.windowRules?.rules ?? [], chosen);
        const checked = Logic.check(next);
        if (checked.error !== "")
            return checked.error;
        const error = ConfigService.set("windowRules.rules", checked.value);
        if (error === "")
            console.info(log, `${chosen.length} rule(s) imported`);
        return error;
    }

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
        property var openEffects: []
        property var clientList: []
        property var user: ({ rules: [], errors: [] })
        property string importFile: ""
        property string chooserError: ""
        property string userStatus: "idle"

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

    // The user's rules, through the sandboxed reader.
    CommandRunner {
        id: reader

        label: "user window rules"
        command: ["lua", Quickshell.shellPath("services/hyprland/windowRuleReader.lua"), root.importFile]
        timeoutMs: 10000
        maxOutputChars: 1048576

        onFinished: result => {
            if (result.outcome !== "ok") {
                d.user = { rules: [], errors: [] };
                d.userStatus = "unavailable";
                return;
            }
            d.user = Logic.parseUserRules(result.stdout);
            d.userStatus = "ready";
            console.info(log, `${d.user.rules.length} rule(s) in the user's configuration, ${d.user.errors.length} module(s) not read`);
        }
    }

    // The file dialog: no timeout to speak of, the user takes their time.
    CommandRunner {
        id: chooser

        label: "window rules file dialog"
        timeoutMs: 1800000

        onFinished: result => {
            const path = String(result.stdout ?? "").trim();
            // Cancel: exit 1 and nothing printed.
            if (result.outcome !== "ok" || path === "")
                return;
            if (!path.startsWith("/") || /[\u0000-\u001f]/.test(path)) {
                console.warn(log, "the file dialog gave an unusable path");
                return;
            }
            d.importFile = path;
            root.readUserRules();
        }
    }

    // Open windows, then their effects.
    CommandRunner {
        id: clients

        label: "window rules clients"
        command: ["hyprctl", "-j", "clients"]
        timeoutMs: 5000

        onFinished: result => {
            d.clientList = (result.outcome === "ok" ? Logic.clientsOf(result.stdout, 40) : null) ?? [];
            if (d.clientList.length === 0) {
                d.openEffects = [];
                return;
            }
            effects.command = ["sh", "-c", Logic.EFFECTS_SCRIPT, "sh"].concat(d.clientList.map(c => c.address));
            effects.run();
        }
    }

    CommandRunner {
        id: effects

        label: "window rules effects"
        timeoutMs: 10000

        onFinished: result => d.openEffects = result.outcome === "ok" ? Logic.effectsOf(result.stdout, d.clientList) : []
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

        function chooseFile(): string {
            root.chooseFile();
            return "ok";
        }

        function importFile(): string {
            return root.importFile;
        }

        function readUser(): string {
            root.readUserRules();
            return "ok";
        }

        function readOpen(): string {
            root.readOpenEffects();
            return "ok";
        }

        function openEffects(): string {
            return JSON.stringify(root.openEffects);
        }

        function userRules(): string {
            return JSON.stringify({ status: root.userStatus, rules: root.userRules, errors: root.userErrors });
        }

        function importRules(json: string): string {
            let names = [];
            try {
                names = JSON.parse(json);
            } catch (e) {
                return "invalid JSON";
            }
            return root.importRules(names) || "ok";
        }
    }
}
