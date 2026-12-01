pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "panelLogic.js" as Logic

// Shared panel state (DESIGN_PATTERNS.md §20): which panel is open, on which
// monitor, and in which mode ("hover" or "pinned"; see panelLogic.js). Bars
// and modules read it and request changes; they never keep their own copy.
//
// A panel is named after the widget id that owns it. An empty screen name
// means the first monitor.
//
// IPC: `qs ipc call panels open <name> [screen]`, `close`,
// `toggle <name> [screen]` and `status` (JSON { name, screen, mode }).
Singleton {
    id: root

    readonly property string status: "ready"
    readonly property string errorString: ""

    readonly property string activeName: d.state.name
    readonly property string activeScreen: d.state.screen
    readonly property string mode: d.state.mode

    function resolveScreen(screen: string): string {
        if (screen !== "")
            return screen;
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "";
    }

    function open(name: string, screen: string, mode: string) {
        d.apply(Logic.open(d.state, name, root.resolveScreen(screen), mode), `open ${name}`);
    }

    function close(name: string) {
        d.apply(Logic.close(d.state, name), "close");
    }

    function closeHover(name: string) {
        d.apply(Logic.closeHover(d.state, name), `close hover ${name}`);
    }

    function toggle(name: string, screen: string) {
        d.apply(Logic.toggle(d.state, name, root.resolveScreen(screen)), `toggle ${name}`);
    }

    function isOpen(name: string, screen: string): bool {
        return d.state.name === name && d.state.screen === screen;
    }

    QtObject {
        id: d

        property var state: Logic.CLOSED

        function apply(next, reason) {
            if (Logic.same(next, d.state))
                return;
            d.state = next;
            console.debug(log, `${reason}: ${next.name === "" ? "closed" : `${next.name} on "${next.screen}" (${next.mode})`}`);
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.panels"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "panels"

        function open(name: string, screen: string): string {
            if (!Logic.isValidName(name))
                return `error: invalid panel name "${name}"`;
            root.open(name, screen, "pinned");
            return root.activeName === name ? "ok" : "error: not opened";
        }

        function close(): string {
            root.close("");
            return "ok";
        }

        function toggle(name: string, screen: string): string {
            if (!Logic.isValidName(name))
                return `error: invalid panel name "${name}"`;
            root.toggle(name, screen);
            return "ok";
        }

        function status(): string {
            return JSON.stringify({ name: root.activeName, screen: root.activeScreen, mode: root.mode });
        }
    }
}
