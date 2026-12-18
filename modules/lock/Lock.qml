import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.services.session

// Lock screen (COMPONENT_SPECS.md §30, P5-017): a "global" module that locks
// the session with the ext-session-lock protocol while LockService.locked,
// one LockSurface per monitor. The compositor keeps the session locked if
// the shell stops while locked. Registers itself with LockService in a
// Wayland session, so nothing can be locked without it.
Scope {
    id: root

    readonly property bool wayland: (Quickshell.env("WAYLAND_DISPLAY") || "") !== ""

    Component.onCompleted: {
        if (root.wayland)
            LockService.registerHost();
    }
    Component.onDestruction: {
        if (root.wayland)
            LockService.unregisterHost();
    }

    WlSessionLock {
        id: sessionLock

        locked: root.wayland && LockService.locked

        LockSurface {}
    }

    // The compositor confirms the lock (`secure`) at once; without it the
    // session is not locked and LockService is told so.
    Timer {
        interval: 3000
        running: root.wayland && LockService.locked && !sessionLock.secure
        onTriggered: LockService.lockFailed()
    }
}
