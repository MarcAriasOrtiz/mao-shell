pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.services.hyprland
import "windowLogic.js" as Logic

// Open windows (P5-009) from Quickshell's Wayland toplevel management
// (wlr-foreign-toplevel, which Hyprland provides): every window with its
// application id, title, focus and monitors, event-driven, never polled.
//
//   - windows: [{ id, appId, title, activated, screens }]; ids are numbers
//     given by mao-shell, stable while the window is open;
//   - groups(screen, grouped): windowLogic.groups;
//   - activate(id), focusGroup(group) (its next window), close(ids).
//
// IPC: `qs ipc call windows list` (JSON), `activate <id>`.
Singleton {
    id: root

    readonly property bool available: (Quickshell.env("WAYLAND_DISPLAY") || "") !== ""
    readonly property string status: root.available ? "ready" : "unavailable"

    readonly property var windows: root.available ? ToplevelManager.toplevels.values.map(t => ({
        id: d.idOf(t),
        appId: t.appId ?? "",
        title: t.title ?? "",
        activated: t.activated,
        screens: (t.screens ?? []).map(s => s?.name ?? "")
    })) : []

    function groups(screen: string, grouped: bool): var {
        return Logic.groups(root.windows, screen, grouped);
    }

    function activate(id: int): bool {
        const toplevel = d.find(id);
        if (toplevel === null)
            return false;
        // Hyprland ignores activation requests by default
        // (misc:focus_on_activate), so it is asked to focus the window.
        if (!HyprlandService.focusToplevel(toplevel))
            toplevel.activate();
        return true;
    }

    function focusGroup(group: var): bool {
        return root.activate(Logic.nextWindow(group));
    }

    // Asks each window to close; applications may ask the user first.
    function close(ids: var): int {
        let closed = 0;
        for (const id of ids ?? []) {
            const toplevel = d.find(id);
            if (toplevel !== null) {
                toplevel.close();
                closed++;
            }
        }
        console.info(log, `asked ${closed} window(s) to close`);
        return closed;
    }

    QtObject {
        id: d

        // [{ toplevel, id }] of the windows seen, pruned when they close.
        // Changed in place while `windows` is evaluated, so it notifies
        // nothing then (no binding loop); only prune() reassigns it.
        property var known: []
        readonly property var counter: ({ next: 1 })

        function idOf(toplevel): int {
            const entry = d.known.find(k => k.toplevel === toplevel);
            if (entry)
                return entry.id;
            const id = d.counter.next++;
            d.known.push({ toplevel: toplevel, id: id });
            return id;
        }

        function find(id: int): var {
            return d.known.find(k => k.id === id)?.toplevel ?? null;
        }

        function prune() {
            const open = ToplevelManager.toplevels.values;
            d.known = d.known.filter(k => open.includes(k.toplevel));
        }
    }

    Connections {
        target: root.available ? ToplevelManager.toplevels : null

        function onValuesChanged() {
            d.prune();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.windows"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "windows"

        function list(): string {
            return JSON.stringify(root.windows);
        }

        function activate(id: int): string {
            return root.activate(id) ? "ok" : "not found";
        }
    }
}
