pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.applications
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import qs.services.wallpaper
import "bootThemeLogic.js" as Logic

// The boot menu (rEFInd) with the desktop's wallpaper and colours
// (COMPONENT_SPECS.md §30.5, P5-037). scripts/boot-theme.sh makes the images
// and changes rEFInd; here only what it needs to know, a preview without root
// and the terminal where it asks for the password. Nothing is changed without
// that, so the menu does not follow the desktop by itself.
//
//   - status: "initializing", "missing" (no readable rEFInd), "off",
//     "applied", "outdated" (applied with another look) or "error";
//   - previewStatus: "", "making", "ready" or "failed"; previewSource: its
//     image.
//
// MAO_SHELL_REFIND_DIR replaces rEFInd's folder, then without sudo (tests,
// nested sessions). IPC: `qs ipc call bootTheme status`, `look`, `refresh`,
// `preview`, `apply`, `revert`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property string previewStatus: d.previewStatus
    readonly property string previewSource: d.previewStatus === "ready" ? `file://${root.previewFile}?${d.revision}` : ""
    readonly property string previewFile: `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/mao-shell/boot-preview.png`
    readonly property string script: Quickshell.shellPath("scripts/boot-theme.sh")
    readonly property bool ready: ConfigService.status !== "initializing" && ThemeService.status !== "initializing" && WallpaperService.status !== "initializing" && MonitorService.status !== "initializing"
    readonly property string look: Logic.text({
        palette: ThemeService.appliedPalette,
        highContrast: ThemeService.highContrast,
        opacity: ThemeService.surfaceOpacity,
        blur: ThemeService.blurEnabled,
        size: Logic.size(MonitorService.monitors),
        background: WallpaperService.current
    })

    onLookChanged: settle.restart()
    onReadyChanged: settle.restart()

    function refresh() {
        settle.restart();
    }

    // Makes the preview again if the look is another one.
    function preview() {
        if (!root.ready || painter.running || (d.previewStatus === "ready" && d.previewed === root.look))
            return;
        d.previewed = root.look;
        painter.command = ["bash", root.script, "preview", root.previewFile, "--look", root.look];
        d.previewStatus = painter.run() ? "making" : "failed";
    }

    // Opens a terminal with the change; "" or the key of what failed.
    function apply(): string {
        return d.open("apply");
    }

    function revert(): string {
        return d.open("revert");
    }

    QtObject {
        id: d

        property string status: "initializing"
        property string previewStatus: ""
        property string previewed: ""
        property int revision: 0

        function open(action: string): string {
            if (d.status === "missing" || d.status === "initializing")
                return "settings.boot.missing";
            return ApplicationService.runInTerminal(Logic.terminalCommand(root.script, action, root.look, TranslationService.tr("updates.close")));
        }
    }

    // A new wallpaper changes the image, then the palette: asked once.
    Timer {
        id: settle

        interval: 1500
        running: true
        onTriggered: {
            if (!root.ready)
                return;
            if (reader.running) {
                settle.restart();
                return;
            }
            reader.command = ["bash", root.script, "status", "--look", root.look];
            reader.run();
        }
    }

    CommandRunner {
        id: reader

        label: "boot menu"
        onFinished: result => d.status = result.outcome === "ok" ? Logic.status(result.stdout) : "error"
    }

    CommandRunner {
        id: painter

        label: "boot menu preview"
        timeoutMs: 60000
        onFinished: result => {
            d.revision++;
            d.previewStatus = result.outcome === "ok" ? "ready" : "failed";
            // Changed meanwhile: once more.
            if (result.outcome === "ok" && d.previewed !== root.look)
                root.preview();
        }
    }

    IpcHandler {
        target: "bootTheme"

        function status(): string {
            return `${root.status} ${root.previewStatus}`.trim();
        }

        function look(): string {
            return root.ready ? root.look : "";
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }

        function preview(): string {
            root.preview();
            return "ok";
        }

        function apply(): string {
            const failed = root.apply();
            return failed === "" ? "ok" : `error: ${failed}`;
        }

        function revert(): string {
            const failed = root.revert();
            return failed === "" ? "ok" : `error: ${failed}`;
        }
    }
}
