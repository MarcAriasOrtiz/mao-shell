pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.theme
import qs.services.wallpaper
import "loginThemeLogic.js" as Logic

// Keeps the login screen (themes/sddm/mao-shell, COMPONENT_SPECS.md §30.4,
// P5-036) with the desktop's wallpaper and palette: writes theme.conf.user and
// copies of the background in a folder of the user's that SDDM can read. That
// folder is made by scripts/login-theme.sh; without it nothing is done.
//
// The background is the wallpaper's image, and with a Wallpaper Engine video
// (`login.video`) the video itself; its other kinds only have a still image.
//
//   - status: "initializing", "applied", "missing" (not installed) or "error".
//
// MAO_SHELL_LOGIN_DIR replaces the folder (tests, nested sessions). IPC: `qs
// ipc call loginTheme status`, `refresh`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property string directory: Quickshell.env("MAO_SHELL_LOGIN_DIR") || "/var/lib/mao-shell-login"
    readonly property bool ready: ConfigService.status !== "initializing" && ThemeService.status !== "initializing" && WallpaperService.status !== "initializing" && EngineService.status !== "initializing"
    readonly property string text: Logic.values({
        palette: ThemeService.appliedPalette,
        highContrast: ThemeService.highContrast,
        language: TranslationService.language,
        opacity: ThemeService.surfaceOpacity,
        blur: ThemeService.blurEnabled,
        motion: ThemeService.moving,
        scale: ThemeService.uiScale,
        font: ThemeService.font,
        fontMono: ThemeService.fontMono
    })
    readonly property string background: WallpaperService.current
    readonly property var animated: EngineService.current === "" ? null : EngineService.items.find(i => i.engine === EngineService.current) ?? null
    readonly property string video: (ConfigService.values.login?.video ?? true) && root.animated?.type === "video" && root.animated.file ? `${root.animated.dir}/${root.animated.file}` : ""
    readonly property var wanted: Logic.command(root.directory, root.text, root.background, root.video)
    readonly property string key: JSON.stringify(root.wanted)

    onKeyChanged: settle.restart()
    onReadyChanged: settle.restart()

    // Writes it again, for example after installing the login screen.
    function refresh() {
        settle.restart();
    }

    // A new wallpaper changes the image, then the palette: written once.
    Timer {
        id: settle

        interval: 3000
        running: true
        onTriggered: {
            if (!root.ready || writer.running)
                return;
            writer.command = root.wanted;
            writer.run();
        }
    }

    QtObject {
        id: d

        property string status: "initializing"
    }

    CommandRunner {
        id: writer

        label: "login screen"
        // A long video takes a while to copy.
        timeoutMs: 60000
        onFinished: result => {
            // Changed meanwhile: once more.
            if (JSON.stringify(writer.command) !== root.key)
                settle.restart();
            const status = result.outcome === "ok" ? result.stdout.trim() : "error";
            if (status !== d.status)
                console.info(log, `login screen: ${status}`);
            d.status = status;
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.login"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "loginTheme"

        function status(): string {
            return root.status;
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }
    }
}
