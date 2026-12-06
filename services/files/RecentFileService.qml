pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import "recentLogic.js" as Logic

// Recently used files (COMPONENT_SPECS.md §25) from the freedesktop
// recently-used.xbel that GTK and KDE applications keep; when it is missing,
// there is no list (status "unavailable"). Opening files, their folders and
// the file manager goes through xdg-open, so the user's default applications
// are used.
//
//   - refresh(): reads it again (when the files view is shown; no polling);
//     files: [{ path, name, dir (with "~"), folder, time (ms) }], newest
//     first, only files that still exist, at most MAX_SHOWN;
//   - open(path), openFolder(path): one of `files`; openFileManager(): the
//     home folder. Each returns "" or a translation key.
//
// File names are never logged. IPC: `qs ipc call recent refresh`, `list`.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    // MAO_SHELL_RECENT_FILE in nested sessions.
    readonly property string source: Quickshell.env("MAO_SHELL_RECENT_FILE")
        || `${Quickshell.env("XDG_DATA_HOME") || `${root.home}/.local/share`}/recently-used.xbel`
    readonly property var files: d.files
    readonly property string status: d.status

    function refresh(): bool {
        if (reader.running || checker.running)
            return true;
        if (d.status !== "ready")
            d.status = "loading";
        reader.command = ["sh", "-c", Logic.READ_SCRIPT, "sh", root.source, String(Logic.MAX_BYTES)];
        return reader.run();
    }

    function open(path: string): string {
        return d.launch(path, false);
    }

    function openFolder(path: string): string {
        return d.launch(path, true);
    }

    function openFileManager(): string {
        if (opener.status === "unavailable")
            return "files.error.noOpener";
        Quickshell.execDetached({ command: ["xdg-open", root.home], workingDirectory: root.home });
        return "";
    }

    QtObject {
        id: d

        property var files: []
        property string status: "idle"

        function launch(path: string, folder: bool): string {
            const file = d.files.find(f => f.path === path);
            if (file === undefined)
                return "files.error.notFound";
            if (opener.status === "unavailable")
                return "files.error.noOpener";
            Quickshell.execDetached({ command: ["xdg-open", folder ? file.folder : file.path], workingDirectory: root.home });
            return "";
        }
    }

    CommandRunner {
        id: reader

        label: "recent files"
        timeoutMs: 10000
        maxOutputChars: Logic.MAX_BYTES + 1024
        onFinished: result => {
            if (result.outcome !== "ok") {
                d.files = [];
                d.status = result.exitCode === 2 ? "unavailable" : "error";
                return;
            }
            const candidates = Logic.parse(result.stdout, Logic.MAX_CANDIDATES);
            if (candidates.length === 0) {
                d.files = [];
                d.status = "ready";
                return;
            }
            checker.candidates = candidates;
            checker.command = ["sh", "-c", Logic.EXISTS_SCRIPT, "sh"].concat(candidates.map(c => c.path));
            if (!checker.run())
                d.status = "error";
        }
    }

    CommandRunner {
        id: checker

        property var candidates: []

        label: "recent files check"
        timeoutMs: 10000
        onFinished: result => {
            if (result.outcome !== "ok") {
                d.status = "error";
                return;
            }
            const existing = Logic.parseExisting(result.stdout);
            d.files = checker.candidates.filter(c => existing.has(c.path)).slice(0, Logic.MAX_SHOWN).map(c => Logic.entry(c, root.home));
            d.status = "ready";
            console.debug(log, `${d.files.length} recent file(s)`);
        }
    }

    // Only checks that xdg-open exists, once.
    CommandRunner {
        id: opener

        label: "xdg-open"
        command: ["xdg-open", "--version"]
        timeoutMs: 5000
        Component.onCompleted: opener.run()
    }

    LoggingCategory {
        id: log
        name: "mao.services.recent"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "recent"

        function refresh(): string {
            return root.refresh() ? "ok" : "error";
        }

        function list(): string {
            return JSON.stringify({ status: root.status, files: root.files });
        }

        function open(path: string): string {
            const e = root.open(path);
            return e === "" ? "ok" : e;
        }

        function folder(path: string): string {
            const e = root.openFolder(path);
            return e === "" ? "ok" : e;
        }
    }
}
