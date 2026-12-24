pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "keyboardLogic.js" as Logic

// qmllint disable import

// Keyboard layouts of Hyprland (P5-008): the layouts of the main keyboard
// and the active one, read with `hyprctl -j devices` at start and again after
// Hyprland's `activelayout` and `configreloaded` events (no polling); next()
// switches every keyboard to the next layout (`hyprctl switchxkblayout all
// next`).
//
//   status: "initializing", "ready" or "unavailable" (no hyprctl or no usable
//   answer); layouts: [{ code, variant, label }]; index; label ("ES");
//   keymap ("Spanish"); multiple: more than one layout to switch between.
//
// Chosen layouts (P5-029, keyboard.layouts, [{ layout, variant }]): applied
// to Hyprland at start and on every change with `hyprctl eval` (Lua
// configuration; `keyword` for hyprland.conf), never by editing the user's
// files. Before the first change, Hyprland's own kb_layout and kb_variant
// are kept in $XDG_RUNTIME_DIR/mao-shell/keyboard-<instance>.json; an empty
// list puts them back. The active layout is kept when it is still chosen.
// Entries xkb does not know (catalog: evdev.lst) are left out.
//   catalog: [{ layout, variant, name }] (every layout and variant);
//   nameOf(layout, variant); applyError: "" or what failed.
//
// IPC: `qs ipc call keyboard status` (JSON), `next`, `refresh`, `select <n>`.
Singleton {
    id: root

    readonly property string status: d.parsed === undefined ? "initializing" : d.parsed ? "ready" : "unavailable"
    readonly property bool available: root.status === "ready"
    readonly property var layouts: d.parsed ? d.parsed.layouts : []
    readonly property int index: d.parsed ? d.parsed.index : 0
    readonly property string label: root.layouts[root.index]?.label ?? ""
    readonly property string keymap: d.parsed ? d.parsed.keymap : ""
    readonly property bool multiple: root.layouts.length > 1
    readonly property var catalog: d.catalog
    readonly property string applyError: d.applyError
    readonly property var chosen: Logic.chosenFrom(ConfigService.values.keyboard?.layouts)
    // MAO_SHELL_KEYBOARD_STATE replaces it in tests.
    readonly property string stateFile: Quickshell.env("MAO_SHELL_KEYBOARD_STATE") || `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/keyboard-${(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "none").replace(/[^A-Za-z0-9_]/g, "")}.json`

    function nameOf(layout: string, variant: string): string {
        return Logic.nameOf(d.catalog, layout, variant);
    }

    onChosenChanged: d.sync()

    function refresh(): bool {
        if (reader.running) {
            d.again = true;
            return true;
        }
        return reader.run() || d.fail();
    }

    // Returns false when there is nothing to switch to or hyprctl cannot run.
    function next(): bool {
        if (!root.multiple)
            return false;
        if (!switcher.run()) {
            console.warn(log, "could not switch the keyboard layout");
            return false;
        }
        return true;
    }

    // Switches every keyboard to the layout at `index` (the widget's panel,
    // P5-029). Returns false when there is no such layout or hyprctl cannot
    // run.
    function select(index: int): bool {
        if (index < 0 || index >= root.layouts.length)
            return false;
        if (index === root.index)
            return true;
        selector.command = Logic.switchToCommand(index);
        if (!selector.run()) {
            console.warn(log, "could not switch the keyboard layout");
            return false;
        }
        return true;
    }

    QtObject {
        id: d

        // undefined until read, null when not usable.
        property var parsed: undefined
        property bool again: false
        property var catalog: []
        property var rawCatalog: null
        property string applyError: ""
        // "" or the step running: "save", "apply", "switch", "restore".
        property string step: ""
        property bool resync: false
        // The list being applied, and the layout active before it.
        property var target: []
        property var before: null
        property bool lua: true

        // Applies keyboard.layouts when Hyprland does not have them yet.
        function sync() {
            if (d.parsed === undefined || d.rawCatalog === null)
                return;
            if (d.step !== "") {
                d.resync = true;
                return;
            }
            const wanted = Logic.known(root.chosen, d.rawCatalog);
            if (wanted.length < root.chosen.length)
                console.warn(log, `${root.chosen.length - wanted.length} keyboard layout(s) unknown to xkb, left out`);
            d.target = wanted;
            if (wanted.length === 0) {
                // Hyprland's own again, when mao-shell changed them.
                d.step = "restore";
                runner.command = ["sh", "-c", Logic.READ_ORIGINAL_SCRIPT, "sh", root.stateFile];
            } else {
                if (d.parsed && Logic.sameLayouts(wanted, d.parsed.layouts))
                    return;
                d.before = d.parsed ? d.parsed.layouts[d.parsed.index] ?? null : null;
                d.step = "save";
                runner.command = ["sh", "-c", Logic.SAVE_ORIGINAL_SCRIPT, "sh", root.stateFile];
            }
            if (!runner.run())
                d.done("could not run hyprctl");
        }

        function set(opts: var) {
            const command = Logic.applyCommand(opts, d.lua);
            if (command === null) {
                d.done("invalid layout");
                return;
            }
            runner.command = command;
            if (!runner.run())
                d.done("could not run hyprctl");
        }

        function done(error: string) {
            d.applyError = error;
            if (error !== "")
                console.warn(log, `keyboard layouts: ${error}`);
            d.step = "";
            root.refresh();
            if (d.resync) {
                d.resync = false;
                d.sync();
            }
        }

        function fail(): bool {
            if (d.parsed === undefined)
                d.parsed = null;
            return false;
        }
    }

    CommandRunner {
        id: reader

        label: "keyboard layouts"
        command: ["hyprctl", "-j", "devices"]
        timeoutMs: 5000
        onFinished: result => {
            const parsed = result.outcome === "ok" ? Logic.parseDevices(result.stdout) : null;
            if (parsed === null && d.parsed !== null)
                console.info(log, "no keyboard layouts from hyprctl");
            const first = d.parsed === undefined;
            d.parsed = parsed;
            if (first)
                d.sync();
            if (d.again) {
                d.again = false;
                root.refresh();
            }
        }
    }

    // The steps of applying keyboard.layouts.
    CommandRunner {
        id: runner

        label: "keyboard layouts apply"
        timeoutMs: 5000
        onFinished: result => {
            switch (d.step) {
            case "save":
                if (result.outcome !== "ok" || Logic.parseOriginal(result.stdout) === null) {
                    d.done("could not keep Hyprland's own layouts");
                    return;
                }
                d.step = "apply";
                d.set(Logic.options(d.target));
                return;
            case "apply":
                if (result.outcome === "ok" && d.lua && !Logic.evalWorked(result.stdout)) {
                    // Not a Lua configuration: hyprland.conf's keyword.
                    d.lua = false;
                    d.set(Logic.options(d.target));
                    return;
                }
                if (result.outcome !== "ok") {
                    d.done(`hyprctl ${result.outcome}`);
                    return;
                }
                console.info(log, `layouts applied: ${Logic.options(d.target).layout}`);
                const i = Logic.indexIn(d.target, d.before);
                if (i > 0) {
                    d.step = "switch";
                    runner.command = Logic.switchToCommand(i);
                    if (runner.run())
                        return;
                }
                d.done("");
                return;
            case "switch":
                d.done("");
                return;
            case "restore": {
                const original = result.outcome === "ok" ? Logic.parseOriginal(result.stdout) : null;
                if (original === null) {
                    // Nothing was changed by mao-shell.
                    d.done("");
                    return;
                }
                d.step = "restored";
                d.set(original);
                return;
            }
            case "restored":
                if (result.outcome === "ok" && d.lua && !Logic.evalWorked(result.stdout)) {
                    d.lua = false;
                    d.step = "restore";
                    runner.command = ["sh", "-c", Logic.READ_ORIGINAL_SCRIPT, "sh", root.stateFile];
                    runner.run();
                    return;
                }
                if (result.outcome === "ok") {
                    console.info(log, "Hyprland's own layouts back");
                    d.step = "forget";
                    runner.command = ["rm", "-f", "--", root.stateFile];
                    if (runner.run())
                        return;
                }
                d.done(result.outcome === "ok" ? "" : `hyprctl ${result.outcome}`);
                return;
            case "forget":
                d.done("");
                return;
            }
        }
    }

    // xkb's layouts and variants, once.
    CommandRunner {
        id: catalogReader

        label: "keyboard layout catalog"
        command: ["cat", "--", Logic.RULES_FILE]
        timeoutMs: 5000
        maxOutputChars: 1048576
        onFinished: result => {
            d.rawCatalog = Logic.parseCatalog(result.outcome === "ok" ? result.stdout : "");
            d.catalog = Logic.choices(d.rawCatalog);
            if (d.catalog.length === 0)
                console.info(log, `no xkb layout list at ${Logic.RULES_FILE}`);
            d.sync();
        }
    }

    CommandRunner {
        id: selector

        label: "keyboard layout select"
        timeoutMs: 5000
        onFinished: root.refresh()
    }

    CommandRunner {
        id: switcher

        label: "keyboard layout switch"
        command: Logic.switchCommand()
        timeoutMs: 5000
        // Hyprland's activelayout event reads them again; this covers a
        // session without events (no Hyprland socket in the shell).
        onFinished: root.refresh()
    }

    Connections {
        target: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== "" ? Hyprland : null

        function onRawEvent(event) {
            if (Logic.refreshesOn(event.name))
                root.refresh();
        }
    }

    Component.onCompleted: {
        root.refresh();
        catalogReader.run();
    }

    LoggingCategory {
        id: log
        name: "mao.services.keyboard"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "keyboard"

        function status(): string {
            return JSON.stringify({ status: root.status, layouts: root.layouts.map(l => l.label), index: root.index, label: root.label, keymap: root.keymap,
                chosen: root.chosen, catalog: d.catalog.length, applyError: root.applyError });
        }

        function next(): string {
            return root.next() ? "ok" : "nothing to switch";
        }

        function refresh(): string {
            return root.refresh() ? "ok" : "unavailable";
        }

        function select(index: int): string {
            return root.select(index) ? "ok" : "no such layout";
        }
    }
}
