pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.services.panels
import qs.services.session
import qs.services.theme
import qs.services.wallpaper

// Lock screen (COMPONENT_SPECS.md §30, P5-017): a "global" module that locks
// the session with the ext-session-lock protocol while LockService.locked,
// one LockSurface per monitor. The compositor keeps the session locked if
// the shell stops while locked. Registers itself with LockService in a
// Wayland session, so nothing can be locked without it.
//
// The way in and out (user requests 2026-12-18), at the full motion level:
//   - in: every monitor is captured (grim, into a private runtime folder)
//     and then locked; the lock surfaces start as the capture and blur it
//     slowly. From the desktop the bars leave first (and a panel that was
//     just closed is waited for); from the power menu its buttons go quickly
//     and its blurred backdrop is captured, the blur carrying on from it at
//     speed, and the menu is closed behind the lock. Locking waits for the captures at most
//     captureLimitMs. Once locked, a curtain (an overlay layer above
//     everything, with the same blurred picture) comes up behind the lock;
//   - out: after the right password the clock and field fade, the lock is
//     released over the curtain, and the curtain fades away over the live
//     desktop while the bars slide back in; the captures are deleted.
// Without grim, or below the full motion level, it locks at once over the
// wallpaper and unlocks with a short fade.
Scope {
    id: root

    readonly property bool wayland: (Quickshell.env("WAYLAND_DISPLAY") || "") !== ""
    readonly property string captureDir: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/lock`
    // Counted from the capture's start (after a closing panel).
    readonly property int captureLimitMs: 800
    readonly property int curtainMs: 1500
    // After a reload of the shell while locked, the new lock is asked for
    // while the old one still holds the session, and the compositor refuses
    // it: it is asked again a moment later, a few times (Hyprland takes it
    // over only with misc:allow_session_lock_restore; without it, Hyprland
    // keeps the session locked behind its own notice).
    property bool waiting: false
    property int retries: 0
    // Capturing the monitors before locking.
    property bool capturing: false
    // Locking from the power menu, which is closed once locked.
    property bool fromMenu: false
    // The lock's blur starts already moving (it carries on from the menu's
    // buttons leaving) instead of easing in.
    property bool quickStart: false
    // Screen name -> file URL of its capture.
    property var captures: ({})
    // After a right password: the clock and field fade (LockSurface), then
    // the lock is released over the curtain.
    property bool leaving: false
    property bool curtain: false
    property real curtainOpacity: 1
    // When the last panel or menu was closed (ms).
    property real panelClosedAt: 0

    function startCapture() {
        root.captures = {};
        root.fromMenu = false;
        root.quickStart = false;
        if (!ThemeService.moving || !root.wayland || Quickshell.screens.length === 0)
            return;
        root.capturing = true;
        if (PanelService.activeName === "power-menu") {
            // Its buttons go quickly; its blurred backdrop is captured the
            // moment they are gone, and the lock blurs on from it.
            root.fromMenu = true;
            root.quickStart = true;
            LockService.setEntering(true);
            captureDelay.interval = 320;
        } else {
            // The bars leave first, so they are not in the capture; Hyprland
            // also fades a just closed panel's blurred backdrop out.
            ThemeService.revealPalette();
            const closing = Math.max(0, ThemeService.panelCloseDuration + 250 - (Date.now() - root.panelClosedAt));
            captureDelay.interval = Math.max(150, closing);
        }
        captureDelay.restart();
    }

    function endCapture(files: var) {
        captureLimit.stop();
        captureDelay.stop();
        root.captures = files;
        root.capturing = false;
    }

    readonly property string wallpaperUrl: WallpaperService.current === "" ? "" : `file://${WallpaperService.current}`

    function pictureOf(name: string): string {
        return root.captures[name] ?? root.wallpaperUrl;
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
            if (sessionLock.locked) {
                // The power menu goes, behind the lock.
                if (root.fromMenu) {
                    root.fromMenu = false;
                    PanelService.close("power-menu");
                    LockService.setEntering(false);
                }
                // The curtain comes up now, hidden behind the lock: Hyprland
                // animates a new layer in, which is long over by the unlock.
                if (ThemeService.moving) {
                    root.curtainOpacity = 1;
                    root.curtain = true;
                }
                return;
            }
            // A lock that ends otherwise (refused) takes its curtain along.
            if (!root.leaving && !curtainFade.running)
                root.curtain = false;
            // And the power menu gets its buttons back.
            if (root.fromMenu && !root.capturing) {
                root.fromMenu = false;
                LockService.setEntering(false);
            }
            if (root.waiting || root.capturing || root.leaving || !root.wayland || !LockService.locked)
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
            quickStart: root.quickStart
            // Known before the surface knows its screen.
            expected: Object.keys(root.captures).length > 0
            // The surface's screen has a name at run time; its type
            // information does not list it.
            capture: root.captures[screen ? screen.name : ""] ?? "" // qmllint disable missing-property
        }
    }

    // The curtain the session is unlocked under: one overlay per monitor,
    // click-through, above the bars.
    Variants {
        model: root.curtain ? Quickshell.screens : []

        // Quickshell creates PanelWindow at runtime; the linter wrongly
        // reports it as uncreatable.
        // qmllint disable uncreatable-type
        PanelWindow {
            // qmllint enable uncreatable-type
            id: curtainWindow

            required property var modelData

            screen: curtainWindow.modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "mao-shell-curtain"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            LockBackdrop {
                anchors.fill: parent
                opacity: root.curtainOpacity
                source: root.pictureOf(curtainWindow.modelData.name)
                fallback: root.wallpaperUrl
                sync: true
            }
        }
    }

    Connections {
        target: LockService

        // Before `locked`, so the session is never locked and then let go
        // for the capture.
        function onAboutToLock() {
            root.startCapture();
        }

        // Before `locked` turns false, so the lock is held for the way out.
        function onAboutToUnlock() {
            root.leaving = true;
            // The bars go away behind the lock, to come back once it is gone.
            if (ThemeService.moving)
                ThemeService.revealPalette();
            leaveContent.interval = ThemeService.moving ? 500 : ThemeService.fadeDuration;
            leaveContent.restart();
        }
    }

    Connections {
        target: PanelService

        function onActiveNameChanged() {
            if (PanelService.activeName === "")
                root.panelClosedAt = Date.now();
        }
    }

    // A moment for the bars (or the menu's buttons, or a closing panel) to
    // be gone, then the capture.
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
        // Each monitor whose capture is complete uses it (LockSurface falls
        // back to the wallpaper for a missing file).
        onTriggered: {
            console.info(log, "some captures too slow, locking with those done");
            const files = {};
            for (const s of Quickshell.screens)
                files[s.name] = `file://${root.captureDir}/${s.name}.ppm`;
            capturer.cancel();
            root.endCapture(files);
        }
    }

    // $1 the folder, then pairs of output name and file: every output at
    // once with grim (no compression), privately, each into a temporary file
    // moved into place when complete (grim waits for a frame, which a
    // monitor that is off never draws); the names of those captured.
    readonly property string captureScript: 'dir=$1; shift; umask 077; mkdir -p "$dir" || exit 1; '
        + 'while [ $# -ge 2 ]; do (grim -t ppm -o "$1" "$2.tmp" 2>/dev/null && mv -f "$2.tmp" "$2" && echo "$1") & shift 2; done; wait; true'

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

    // The clock and field are gone: the lock goes, over the curtain.
    Timer {
        id: leaveContent

        onTriggered: {
            if (!ThemeService.moving) {
                root.finishLeaving();
                return;
            }
            // The curtain is normally up since the lock; otherwise (after a
            // reload) it gets a moment for Hyprland to bring it in.
            release.interval = root.curtain ? 60 : 700;
            root.curtainOpacity = 1;
            root.curtain = true;
            release.restart();
        }
    }

    Timer {
        id: release

        onTriggered: {
            // Fading before the lock goes, so the lock's end keeps it.
            curtainFade.restart();
            // The bars slide back in under the fading curtain.
            ThemeService.releaseColors();
            root.leaving = false;
        }
    }

    NumberAnimation {
        id: curtainFade

        target: root
        property: "curtainOpacity"
        from: 1
        to: 0
        duration: root.curtainMs
        easing.type: Easing.InOutCubic
        onFinished: root.finishLeaving()
    }

    function finishLeaving() {
        root.leaving = false;
        root.curtain = false;
        root.captures = {};
        cleaner.run();
        ThemeService.releaseColors();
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
