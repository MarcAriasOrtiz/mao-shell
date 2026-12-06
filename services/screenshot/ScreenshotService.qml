pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "screenshotLogic.js" as Logic

// Screenshots (COMPONENT_SPECS.md §24) with the installed flameshot, which
// keeps its region selection, drawing, colour and clipboard tools. mao-shell
// only starts it, with the destination folder and the clipboard copy as
// arguments; flameshot's configuration is never changed.
//
//   - available: flameshot is installed (checked once); status
//     "initializing", "ready" or "unavailable";
//   - folder: where screenshots go: setting `screenshot.directory`, else
//     "Screenshots" in the user's pictures folder; copy: also copy each
//     screenshot to the clipboard (`screenshot.copy`);
//   - take(mode, delayMs): "region" (flameshot's selection) or "full" (every
//     monitor), after delayMs (so a panel that asked for it is closed
//     first). Returns "" or a translation key; busy while flameshot runs;
//     error: the translation key of the last failure, or "".
//   - openFolder(): creates the folder when needed and opens it with the
//     default file manager. Returns "" or a translation key.
//
// IPC: `qs ipc call screenshot status`, `take <mode>`, `folder`, `open`.
// File names are never logged.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string status: d.flameshot === null ? "initializing" : d.flameshot ? "ready" : "unavailable"
    readonly property bool available: d.flameshot === true
    readonly property string folder: Logic.folderFor(ConfigService.values.screenshot?.directory ?? "", d.pictures, root.home)
    readonly property bool copy: ConfigService.values.screenshot?.copy ?? true
    readonly property bool busy: capturer.running
    readonly property string error: d.error

    function take(mode: string, delayMs: int): string {
        if (!root.available)
            return d.fail("screenshot.error.unavailable");
        if (capturer.running)
            return "screenshot.error.busy";
        const args = Logic.captureArgs(mode, root.folder, root.copy, delayMs);
        if (args === null)
            return d.fail(root.folder === "" ? "screenshot.error.folder" : "screenshot.error.mode");
        capturer.command = ["sh", "-c", Logic.CAPTURE_SCRIPT, "sh", root.folder].concat(args);
        if (!capturer.run())
            return d.fail("screenshot.error.failed");
        d.error = "";
        console.info(log, `capture (${mode}) requested`);
        return "";
    }

    function openFolder(): string {
        if (root.folder === "")
            return d.fail("screenshot.error.folder");
        if (!d.xdgOpen)
            return d.fail("screenshot.error.noFileManager");
        Quickshell.execDetached({ command: ["sh", "-c", Logic.OPEN_SCRIPT, "sh", root.folder], workingDirectory: root.home });
        return "";
    }

    QtObject {
        id: d

        // null until checked.
        property var flameshot: null
        property bool xdgOpen: false
        property string pictures: ""
        property string error: ""

        function fail(key: string): string {
            d.error = key;
            return key;
        }
    }

    // flameshot, xdg-open and the pictures folder, once.
    CommandRunner {
        id: tools

        label: "screenshot tools"
        command: ["sh", "-c", "command -v flameshot >/dev/null && echo flameshot; command -v xdg-open >/dev/null && echo xdg-open; command -v xdg-user-dir >/dev/null && printf 'pictures %s\\n' \"$(xdg-user-dir PICTURES)\"; true"]
        timeoutMs: 5000
        onFinished: result => {
            const lines = result.stdout.split("\n");
            d.flameshot = lines.includes("flameshot");
            d.xdgOpen = lines.includes("xdg-open");
            const pictures = lines.find(l => l.startsWith("pictures "));
            const dir = pictures ? pictures.slice(9) : "";
            // xdg-user-dir answers $HOME when the folder is not set.
            d.pictures = dir.replace(/\/+$/, "") === root.home.replace(/\/+$/, "") ? "" : dir;
            console.info(log, d.flameshot ? "ready" : "unavailable: flameshot is not installed");
        }
    }

    CommandRunner {
        id: capturer

        label: "flameshot"
        // flameshot waits for the selection: as long as the user takes.
        timeoutMs: 600000
        onFinished: result => {
            if (result.outcome === "ok")
                return;
            if (result.outcome !== "cancelled") {
                d.error = result.exitCode === 2 ? "screenshot.error.folder" : "screenshot.error.failed";
                console.warn(log, `capture ${result.outcome}`);
            }
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.screenshot"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "screenshot"

        function status(): string {
            return JSON.stringify({ status: root.status, folder: root.folder, copy: root.copy, busy: root.busy, error: root.error });
        }

        function take(mode: string): string {
            const e = root.take(mode, 0);
            return e === "" ? "ok" : e;
        }

        function folder(): string {
            return root.folder;
        }

        function open(): string {
            const e = root.openFolder();
            return e === "" ? "ok" : e;
        }
    }

    Component.onCompleted: tools.run()
}
