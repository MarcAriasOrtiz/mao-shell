pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.services.panels
import qs.services.session
import qs.services.theme

// Lock screen (COMPONENT_SPECS.md §30, P5-017): a "global" module that locks
// the session with the ext-session-lock protocol while LockService.locked,
// one LockSurface per monitor. The compositor keeps the session locked if
// the shell stops while locked. Registers itself with LockService in a
// Wayland session, so nothing can be locked without it.
//
// The way in and out (user request 2026-12-18), at the full motion level:
// the bars go away, every monitor is captured (grim, into a private runtime
// folder) and then locked; the lock surfaces blur the capture in, so the
// desktop seems to blur into the lock screen. After the right password the
// capture comes back into focus, the session is unlocked and the bars slide
// back in; the captures are deleted. Locking waits for the captures at most
// CAPTURE_LIMIT_MS; without grim or below the full motion level it locks at
// once over the wallpaper.
Scope {
    id: root

    readonly property bool wayland: (Quickshell.env("WAYLAND_DISPLAY") || "") !== ""
    readonly property string captureDir: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/lock`
    // Counted from the capture's start (after a closing panel).
    readonly property int captureLimitMs: 800
    // After a reload of the shell while locked, the new lock is asked for
    // while the old one still holds the session, and the compositor refuses
    // it: it is asked again a moment later, a few times (Hyprland takes it
    // over only with misc:allow_session_lock_restore; without it, Hyprland
    // keeps the session locked behind its own notice).
    property bool waiting: false
    property int retries: 0
    // Capturing the monitors before locking.
    property bool capturing: false
    // Screen name -> file URL of its capture.
    property var captures: ({})
    // After a right password the surfaces bring the capture back first
    // (LockSurface), then the session is unlocked.
    property bool leaving: false
    readonly property int leaveMs: ThemeService.moving ? 900 : ThemeService.fadeDuration
    // When the last panel or menu was closed (ms): a capture waits for its
    // closing animation, so locking from the power menu does not catch it
    // half closed.
    property real panelClosedAt: 0

    function startCapture() {
        root.captures = {};
        if (!ThemeService.moving || !root.wayland || Quickshell.screens.length === 0)
            return;
        root.capturing = true;
        // The bars leave first, so they are not in the capture.
        ThemeService.revealPalette();
        // Hyprland also fades the closed panel's blurred backdrop out.
        const closing = Math.max(0, ThemeService.panelCloseDuration + 250 - (Date.now() - root.panelClosedAt));
        captureDelay.interval = Math.max(150, closing);
        captureDelay.restart();
    }

    function endCapture(files: var) {
        captureLimit.stop();
        captureDelay.stop();
        root.captures = files;
        root.capturing = false;
    }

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

        locked: root.wayland && (LockService.locked || root.leaving) && !root.waiting && !root.capturing

        // Quickshell drops `locked` when the compositor refuses the lock;
        // LockService is told, so it does not claim a lock that is not
        // there. `secure` (every surface drawn) is not waited for: a monitor
        // that is off draws nothing, and the session is locked all the same.
        onLockStateChanged: {
            console.info(log, `lock state: locked ${sessionLock.locked}`);
            if (sessionLock.locked || root.waiting || root.capturing || root.leaving || !root.wayland || !LockService.locked)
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
            // The surface's screen has a name at run time; its type
            // information does not list it.
            capture: root.captures[screen.name ?? ""] ?? "" // qmllint disable missing-property
        }
    }

    Connections {
        target: LockService

        // Before `locked`, so the session is never locked and then let go
        // for the capture.
        function onAboutToLock() {
            root.startCapture();
        }

        function onUnlocked() {
            root.leaving = true;
            // The bars go away behind the lock, to come back once it is gone.
            if (ThemeService.moving)
                ThemeService.revealPalette();
            leave.restart();
        }
    }

    Connections {
        target: PanelService

        function onActiveNameChanged() {
            if (PanelService.activeName === "")
                root.panelClosedAt = Date.now();
        }
    }

    // A moment for the bars (and a closing panel) to be gone, then the
    // capture.
    Timer {
        id: captureDelay

        onTriggered: {
            const args = [];
            for (const s of Quickshell.screens) {
                if (/^[A-Za-z0-9._-]+$/.test(s.name))
                    args.push(s.name, `${root.captureDir}/${s.name}.ppm`);
            }
            capturer.command = ["sh", "-c", root.captureScript, "sh", root.captureDir].concat(args);
            captureLimit.restart();
            if (!capturer.run())
                root.endCapture({});
        }
    }

    // Locks without captures when they take too long.
    Timer {
        id: captureLimit

        interval: root.captureLimitMs
        onTriggered: {
            console.info(log, "captures too slow, locking without them");
            capturer.cancel();
            root.endCapture({});
        }
    }

    // $1 the folder, then pairs of output name and file: each output with
    // grim (no compression), privately; the names of those captured.
    readonly property string captureScript: 'dir=$1; shift; umask 077; mkdir -p "$dir" || exit 1; '
        + 'while [ $# -ge 2 ]; do grim -t ppm -o "$1" "$2" 2>/dev/null && echo "$1"; shift 2; done; true'

    CommandRunner {
        id: capturer

        label: "lock captures"
        timeoutMs: 2000
        onFinished: result => {
            if (!root.capturing)
                return;
            const files = {};
            for (const name of result.stdout.split("\n").filter(n => n !== ""))
                files[name] = `file://${root.captureDir}/${name}.ppm`;
            root.endCapture(files);
        }
    }

    // As long as the surfaces' way out.
    Timer {
        id: leave

        interval: root.leaveMs
        onTriggered: {
            root.leaving = false;
            root.captures = {};
            cleaner.run();
            // The bars slide back in over the desktop.
            ThemeService.releaseColors();
        }
    }

    CommandRunner {
        id: cleaner

        label: "lock captures cleanup"
        command: ["rm", "-rf", "--", root.captureDir]
        timeoutMs: 5000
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
