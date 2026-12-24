pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

// Keep the screen on (P5-008): while `active`, mao-shell holds a Wayland idle
// inhibitor, so the idle daemon (hypridle or another one listening to the
// protocol) does not dim, lock or turn the screen off. The inhibitor needs a
// surface (IdleInhibitSurface.qml), created only while active. Not kept across restarts.
//
//   status: "ready", or "unavailable" without Wayland (for example headless).
//
// IPC: `qs ipc call idleInhibit status` (JSON), `set <on|off>`, `toggle`.
Singleton {
    id: root

    readonly property bool available: (Quickshell.env("WAYLAND_DISPLAY") || "") !== ""
    readonly property string status: root.available ? "ready" : "unavailable"
    readonly property bool active: d.active && root.available
    // Whether the inhibitor holds a surface (false while it is being created).
    readonly property bool holding: d.holding

    function setActive(on: bool): bool {
        if (on && !root.available)
            return false;
        if (d.active !== on)
            console.info(log, `keep the screen on: ${on ? "on" : "off"}`);
        d.active = on;
        return true;
    }

    function toggle(): bool {
        return root.setActive(!d.active);
    }

    QtObject {
        id: d

        property bool active: false
        property bool holding: false
    }

    Loader {
        active: root.active
        source: Qt.resolvedUrl("IdleInhibitSurface.qml")

        onLoaded: d.holding = Qt.binding(() => (item as IdleInhibitSurface)?.inhibiting ?? false)
        onActiveChanged: {
            if (!active)
                d.holding = false;
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.idleInhibit"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "idleInhibit"

        function status(): string {
            return JSON.stringify({ status: root.status, active: root.active, holding: root.holding });
        }

        function set(state: string): string {
            if (state !== "on" && state !== "off")
                return "expected on or off";
            return root.setActive(state === "on") ? "ok" : "unavailable";
        }

        function toggle(): string {
            if (!root.toggle())
                return "unavailable";
            return root.active ? "on" : "off";
        }
    }
}
