pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.theme
import "terminalThemeLogic.js" as Logic

// Gives Mao-Term, the reference terminal, mao-shell's look (P5-035,
// COMPONENT_SPECS.md §8.9): writes `desktop.toml` in its folder with the
// applied palette (never a preview) and the `terminal` settings; Mao-Term
// reads it live and puts it over its own config.toml, which is never touched.
// With `terminal.follow` off the file is removed and Mao-Term has its own look
// back. Without Mao-Term nothing is written.
//
//   - status: "initializing", "applied", "off", "missing" (no Mao-Term, or one
//     too old), "foreign" (a desktop.toml of somebody else, left alone) or
//     "error".
//
// MAO_CONFIG_DIR is Mao-Term's own variable for its folder. IPC: `qs ipc call
// terminal status`, `refresh`.
Singleton {
    id: root

    readonly property string status: d.status
    readonly property string directory: Quickshell.env("MAO_CONFIG_DIR") || `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/mao-term`
    readonly property bool ready: ConfigService.status !== "initializing" && ThemeService.status !== "initializing"
    readonly property var settings: Logic.settingsFrom(ConfigService.values.terminal, ConfigService.values.fonts)
    // "" when Mao-Term is to have its own look.
    readonly property string text: root.settings.follow ? Logic.toml(ThemeService.appliedPalette, root.settings, ThemeService.highContrast) : ""

    onTextChanged: Qt.callLater(d.sync)
    onReadyChanged: Qt.callLater(d.sync)
    Component.onCompleted: Qt.callLater(d.sync)

    // Writes it again, for example after installing Mao-Term.
    function refresh() {
        d.sync();
    }

    QtObject {
        id: d

        property string status: "initializing"

        function sync() {
            if (!root.ready || writer.running)
                return;
            writer.command = Logic.command(root.directory, root.text);
            writer.run();
        }
    }

    CommandRunner {
        id: writer

        label: "terminal look"
        timeoutMs: 5000
        onFinished: result => {
            // Changed meanwhile: once more.
            if (writer.command[writer.command.length - 1] !== root.text) {
                Qt.callLater(d.sync);
                return;
            }
            const status = result.outcome === "ok" ? result.stdout.trim() : "error";
            if (status !== d.status)
                console.info(log, `terminal look: ${status}`);
            d.status = status;
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.terminal"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "terminal"

        function status(): string {
            return root.status;
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }
    }
}
