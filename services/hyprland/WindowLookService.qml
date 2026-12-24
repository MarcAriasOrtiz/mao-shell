pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.theme
import "windowLookLogic.js" as Logic

// qmllint disable import

// Window look of Hyprland from Settings → Windows (P5-030): gaps, border
// size, rounding and, with `windows.paletteBorders`, the border colours from
// the palette (color3 active, color0 the others; user decision 2026-12-22).
// Applied at start, on every change of the settings and of the palette, with
// `hyprctl eval` (windowLookLogic.js), never by editing the user's files.
// Before the first change, Hyprland's own values are kept in
// $XDG_RUNTIME_DIR/mao-shell/windows-<instance>.json; when nothing is set
// any more they are put back and the file goes. A configuration reload
// (`configreloaded`) brings Hyprland's own values back by itself, so the file
// is forgotten and what is set is applied again.
//
//   status: "initializing", "ready" or "unavailable" (no usable hyprctl);
//   own: Hyprland's own values { gapsIn, gapsOut, borderSize, rounding }
//        (from the kept file, else the live ones), for Settings;
//   applyError: "" or what failed ("lua": not a Lua configuration).
//
// IPC: `qs ipc call windowLook status` (JSON), `refresh`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property var own: d.own
    readonly property string applyError: d.applyError
    readonly property var settings: Logic.settingsFrom(ConfigService.values.windows)
    // The palette applied (not a preview), for the borders.
    readonly property var palette: root.settings.paletteBorders ? ThemeService.appliedPalette : null
    // MAO_SHELL_WINDOWS_STATE replaces it in tests.
    readonly property string stateFile: Quickshell.env("MAO_SHELL_WINDOWS_STATE") || `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/windows-${(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "none").replace(/[^A-Za-z0-9_]/g, "")}.json`

    // Every change of the configuration makes a new object: only different
    // settings or colours are applied again.
    readonly property string key: JSON.stringify([root.settings, root.palette])

    onKeyChanged: d.sync()

    // Reads Hyprland's own values again and applies what is set.
    function refresh() {
        d.sync();
    }

    QtObject {
        id: d

        property string status: "initializing"
        property var own: ({})
        property string applyError: ""
        // "" or the step running: "save", "apply", "restore", "restored", "forget", "read".
        property string step: ""
        property bool resync: false
        property bool forgetFirst: false
        property var original: null

        function sync() {
            if (d.step !== "") {
                d.resync = true;
                return;
            }
            if (d.forgetFirst) {
                d.forgetFirst = false;
                d.run("forget", ["rm", "-f", "--", root.stateFile]);
                return;
            }
            if (Logic.anySet(root.settings))
                d.run("save", ["sh", "-c", Logic.SAVE_ORIGINAL_SCRIPT, "sh", root.stateFile].concat(Logic.optionNames()));
            else
                d.run("restore", ["sh", "-c", Logic.READ_ORIGINAL_SCRIPT, "sh", root.stateFile]);
        }

        function run(step: string, command: var) {
            d.step = step;
            runner.command = command;
            if (!runner.run())
                d.done("could not run hyprctl");
        }

        function apply(values: var, next: string) {
            const command = Logic.applyCommand(values);
            if (command === null) {
                d.done("invalid value");
                return;
            }
            d.run(next, command);
        }

        // Hyprland's own values for Settings: the kept ones, else the live ones.
        function readOwn() {
            d.run("read", ["sh", "-c", 'f=$1; shift; if [ -s "$f" ]; then cat -- "$f"; else for o in "$@"; do hyprctl -j getoption "$o" | tr -d "\\n"; echo; done; fi', "sh", root.stateFile].concat(Logic.optionNames()));
        }

        function done(error: string) {
            if (error !== "" && error !== d.applyError)
                console.warn(log, `window look: ${error}`);
            d.applyError = error;
            d.step = "";
            if (d.resync) {
                d.resync = false;
                d.sync();
            }
        }
    }

    // The steps of applying windows.*.
    CommandRunner {
        id: runner

        label: "window look"
        timeoutMs: 5000

        onFinished: result => {
            switch (d.step) {
            case "save": {
                const original = result.outcome === "ok" ? Logic.parseOriginal(result.stdout) : null;
                if (original === null) {
                    d.status = "unavailable";
                    d.done("could not keep Hyprland's own values");
                    return;
                }
                d.original = original;
                d.apply(Logic.desired(root.settings, original, root.palette), "apply");
                return;
            }
            case "apply":
                if (result.outcome !== "ok" || !Logic.evalWorked(result.stdout)) {
                    d.status = result.outcome === "ok" ? "ready" : "unavailable";
                    d.done(result.outcome === "ok" ? "lua" : `hyprctl ${result.outcome}`);
                    return;
                }
                console.info(log, "window look applied");
                d.status = "ready";
                d.applyError = "";
                d.readOwn();
                return;
            case "restore": {
                const original = result.outcome === "ok" ? Logic.parseOriginal(result.stdout) : null;
                if (original === null) {
                    // Nothing was changed by mao-shell.
                    d.applyError = "";
                    d.readOwn();
                    return;
                }
                d.apply(original, "restored");
                return;
            }
            case "restored":
                if (result.outcome !== "ok" || !Logic.evalWorked(result.stdout)) {
                    d.done(result.outcome === "ok" ? "lua" : `hyprctl ${result.outcome}`);
                    return;
                }
                console.info(log, "Hyprland's own window look back");
                d.run("forget", ["rm", "-f", "--", root.stateFile]);
                return;
            case "forget":
                d.step = "";
                d.sync();
                return;
            case "read": {
                const values = result.outcome === "ok" ? Logic.parseOriginal(result.stdout) : null;
                if (values !== null) {
                    d.own = { gapsIn: Logic.shownValue(values.gapsIn), gapsOut: Logic.shownValue(values.gapsOut),
                        borderSize: Logic.shownValue(values.borderSize), rounding: Logic.shownValue(values.rounding) };
                    if (d.status === "initializing")
                        d.status = "ready";
                } else if (d.status === "initializing") {
                    d.status = "unavailable";
                    console.info(log, "no window look from hyprctl");
                }
                d.done(d.applyError);
                return;
            }
            }
        }
    }

    // A configuration reload puts Hyprland's own values back: forget the
    // kept ones (they may have changed) and apply what is set again.
    Connections {
        target: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== "" ? Hyprland : null

        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                d.forgetFirst = true;
                d.sync();
            }
        }
    }

    Component.onCompleted: d.sync()

    LoggingCategory {
        id: log

        name: "mao.services.windows"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "windowLook"

        function status(): string {
            return JSON.stringify({ status: root.status, settings: root.settings, own: root.own, applyError: root.applyError });
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }
    }
}
