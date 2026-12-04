pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import "fileSearchLogic.js" as Logic

// Files of the user's home directory (COMPONENT_SPECS.md §19.3): the
// launcher's file search and opening a file with its default application.
//
//   - fileQuery(text): the query of the launcher's "f " mode, or null;
//   - search(query): searches the home directory, hidden files included, by
//     name (or by path when the query has "/"), substring and fuzzy. The
//     search starts 200 ms after the last change and replaces a search still
//     running, so only the latest query is answered. It runs twice: the
//     first folder levels (results in tens of milliseconds), then the whole
//     home directory, which completes them. find runs through
//     CommandRunner with the query as glob arguments (fileSearchLogic.js),
//     stops after 2000 matches and has a 10 s timeout.
//   - results: [{ path (absolute), name, dir (for display), kind }], best
//     first, at most 50; searchStatus: "idle", "searching", "ready", "error"
//     or "unavailable"; truncated: find stopped at its limit.
//   - open(path): opens one of the current results with xdg-open. Returns ""
//     or a translation key.
//
// File names and queries are never logged. The home directory is $HOME, or
// MAO_SHELL_FILES_ROOT in tests.
//
// IPC: `qs ipc call files search <query>`, `results`, `open <path>`.
Singleton {
    id: root

    readonly property string home: Quickshell.env("MAO_SHELL_FILES_ROOT") || Quickshell.env("HOME") || ""
    readonly property string searchStatus: d.status
    readonly property string query: d.query
    readonly property var results: d.results
    readonly property bool truncated: d.truncated
    readonly property string status: "ready"
    readonly property string errorString: ""

    // The file search part of a launcher query ("f notes" -> "notes"), or
    // null when the query is not in file mode.
    function fileQuery(text: string): var {
        return Logic.query(text);
    }

    function search(query: string) {
        const q = String(query ?? "").trim();
        if (q === d.query && d.status !== "idle")
            return;
        d.query = q;
        d.results = [];
        d.truncated = false;
        if (Logic.patterns(q) === null || root.home === "") {
            debounce.stop();
            finder.cancel();
            d.status = "idle";
            return;
        }
        d.status = "searching";
        debounce.restart();
    }

    function open(path: string): string {
        if (!d.results.some(r => r.path === path))
            return "launcher.files.error.notResult";
        if (opener.status === "unavailable")
            return "launcher.files.error.noOpener";
        Quickshell.execDetached({ command: ["xdg-open", path], workingDirectory: root.home });
        return "";
    }

    QtObject {
        id: d

        property string status: "idle"
        property string query: ""
        property string running: ""
        // The phase of the run in progress: "quick" or "full".
        property string phase: "quick"
        property var results: []
        property bool truncated: false

        function start() {
            const p = Logic.patterns(d.query);
            if (p === null)
                return;
            if (finder.running) {
                // The cancelled run finishes first; the latest query starts then.
                if (d.running !== d.query)
                    finder.cancel();
                return;
            }
            if (d.running !== d.query)
                d.phase = "quick";
            d.running = d.query;
            const depth = d.phase === "quick" ? Logic.QUICK_DEPTH : Logic.FULL_DEPTH;
            finder.command = ["sh", "-c", Logic.SCRIPT, "sh", root.home, p.test, p.substring, p.fuzzy, String(Logic.MAX_FOUND), String(depth)];
            if (!finder.run())
                d.status = finder.status === "unavailable" ? "unavailable" : "error";
        }
    }

    Timer {
        id: debounce

        interval: 200
        onTriggered: d.start()
    }

    CommandRunner {
        id: finder

        label: "file search"
        timeoutMs: 10000
        maxOutputChars: 2097152
        onFinished: result => {
            if (d.running !== d.query || result.outcome === "cancelled") {
                // A stale answer: start the latest query, unless its delay is still running.
                if (d.status === "searching" && !debounce.running)
                    d.start();
                return;
            }
            if (result.outcome !== "ok") {
                d.status = "error";
                return;
            }
            const found = Logic.parse(result.stdout);
            const home = root.home.endsWith("/") ? root.home : `${root.home}/`;
            d.truncated = found.length >= Logic.MAX_FOUND || result.truncated;
            d.results = Logic.rank(found, d.query, Logic.MAX_RESULTS).map(e => ({
                path: home + e.path, name: e.name, dir: Logic.displayDir(e.dir), kind: e.kind
            }));
            console.debug(log, `file search (${d.phase}): ${found.length} match(es)${d.truncated ? ", stopped at the limit" : ""}`);
            // The quick pass already found enough, or there is nothing deeper to see.
            if (d.phase === "quick" && !d.truncated) {
                d.phase = "full";
                d.start();
                return;
            }
            d.status = "ready";
        }
    }

    // Only checks that xdg-open exists (command -v), once.
    CommandRunner {
        id: opener

        label: "xdg-open"
        command: ["xdg-open", "--version"]
        timeoutMs: 5000
        Component.onCompleted: opener.run()
    }

    LoggingCategory {
        id: log
        name: "mao.services.files"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "files"

        function search(query: string): string {
            root.search(query);
            return "ok";
        }

        function results(): string {
            return JSON.stringify({ status: root.searchStatus, query: root.query, truncated: root.truncated, results: root.results });
        }

        function open(path: string): string {
            const error = root.open(path);
            return error === "" ? "ok" : error;
        }
    }
}
