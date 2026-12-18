pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.services.session
import qs.services.theme

// Lock screen (COMPONENT_SPECS.md §30, P5-017): a "global" module that locks
// the session with the ext-session-lock protocol while LockService.locked,
// one LockSurface per monitor. The compositor keeps the session locked if
// the shell stops while locked. Registers itself with LockService in a
// Wayland session, so nothing can be locked without it.
Scope {
    id: root

    readonly property bool wayland: (Quickshell.env("WAYLAND_DISPLAY") || "") !== ""
    // After a reload of the shell while locked, the new lock is asked for
    // while the old one still holds the session, and the compositor refuses
    // it: it is asked again a moment later, a few times (Hyprland takes it
    // over only with misc:allow_session_lock_restore; without it, Hyprland
    // keeps the session locked behind its own notice).
    property bool waiting: false
    property int retries: 0
    // After a right password the surfaces fade out first (LockSurface), then
    // the session is unlocked.
    property bool leaving: false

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

        locked: root.wayland && (LockService.locked || root.leaving) && !root.waiting

        // Quickshell drops `locked` when the compositor refuses the lock;
        // LockService is told, so it does not claim a lock that is not
        // there. `secure` (every surface drawn) is not waited for: a monitor
        // that is off draws nothing, and the session is locked all the same.
        onLockStateChanged: {
            console.info(log, `lock state: locked ${sessionLock.locked}`);
            if (sessionLock.locked || root.waiting || !root.wayland || !LockService.locked)
                return;
            if (!LockService.restored) {
                LockService.lockFailed();
            } else if (root.retries < 5) {
                root.retries += 1;
                root.waiting = true;
                retry.restart();
            } else {
                console.warn(log, "the lock from before the reload could not be taken over");
            }
        }
        onSecureStateChanged: console.info(log, `every lock surface drawn: ${sessionLock.secure}`)

        LockSurface {
            leaving: root.leaving
        }
    }

    Connections {
        target: LockService

        function onUnlocked() {
            root.leaving = true;
            leave.restart();
        }
    }

    // As long as the surfaces' fade.
    Timer {
        id: leave

        interval: ThemeService.fadeDuration === 0 ? 0 : Math.max(ThemeService.fadeDuration, ThemeService.durationSlow * 1.5)
        onTriggered: root.leaving = false
    }

    Timer {
        id: retry

        interval: 1000
        onTriggered: root.waiting = false
    }

    LoggingCategory {
        id: log
        name: "mao.modules.lock"
        defaultLogLevel: LoggingCategory.Info
    }
}
