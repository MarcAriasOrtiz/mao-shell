pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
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
// IPC: `qs ipc call keyboard status` (JSON), `next`, `refresh`.
Singleton {
    id: root

    readonly property string status: d.parsed === undefined ? "initializing" : d.parsed ? "ready" : "unavailable"
    readonly property bool available: root.status === "ready"
    readonly property var layouts: d.parsed ? d.parsed.layouts : []
    readonly property int index: d.parsed ? d.parsed.index : 0
    readonly property string label: root.layouts[root.index]?.label ?? ""
    readonly property string keymap: d.parsed ? d.parsed.keymap : ""
    readonly property bool multiple: root.layouts.length > 1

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

    QtObject {
        id: d

        // undefined until read, null when not usable.
        property var parsed: undefined
        property bool again: false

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
            d.parsed = parsed;
            if (d.again) {
                d.again = false;
                root.refresh();
            }
        }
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

    Component.onCompleted: root.refresh()

    LoggingCategory {
        id: log
        name: "mao.services.keyboard"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "keyboard"

        function status(): string {
            return JSON.stringify({ status: root.status, layouts: root.layouts.map(l => l.label), index: root.index, label: root.label, keymap: root.keymap });
        }

        function next(): string {
            return root.next() ? "ok" : "nothing to switch";
        }

        function refresh(): string {
            return root.refresh() ? "ok" : "unavailable";
        }
    }
}
