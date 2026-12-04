pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import "commandModeLogic.js" as Logic

// The launcher's command mode (COMPONENT_SPECS.md §19.5): runs one
// allow-listed command at a time (commandModeLogic.js) and keeps its output.
// No shell: the words go to CommandRunner as an argument list. Each command
// is its own process, with no input, stopped after 15 s; nothing (variables,
// working directory) carries over from one to the next.
//
//   - run(text): checks and starts a command line. Returns "" or the
//     translation key of why it was refused (the refusal is also kept in the
//     output). Built-ins: "clear" empties the output, "help" lists the
//     allowed commands.
//   - cancel(): stops the running command.
//   - entries: [{ command, stdout, stderr, exitCode, outcome, truncated }],
//     oldest first, at most 20; outcome "running", "ok", "failed",
//     "timeout", "cancelled", "refused" or "unavailable" (with stderr the
//     reason key and its word for "refused").
//   - history: the command lines run in this session, newest last (at most
//     50), for Up/Down. Neither is saved to disk.
//
// IPC: `qs ipc call commands run <line>`, `cancel`, `entries`.
Singleton {
    id: root

    readonly property var entries: d.entries
    readonly property var history: d.history
    readonly property bool running: runner.running
    readonly property var allowed: Logic.names()
    readonly property string status: "ready"
    readonly property string errorString: ""

    // The command part of a launcher query ("!uptime"), or null.
    function lineOf(text: string): var {
        return Logic.line(text);
    }

    function run(text: string): string {
        const line = String(text ?? "").trim();
        if (line === "")
            return "";
        if (runner.running)
            return "launcher.cmd.busy";
        d.remember(line);
        if (line === "clear") {
            d.entries = [];
            return "";
        }
        if (line === "help") {
            d.add({ command: line, stdout: Logic.names().join("  "), stderr: "", exitCode: 0, outcome: "ok", truncated: false });
            return "";
        }
        const tokens = Logic.tokenize(line);
        const checked = tokens.error !== "" ? { argv: [], error: tokens.error, detail: "" } : Logic.check(tokens.words);
        if (checked.error !== "") {
            const key = `launcher.cmd.refused.${checked.error}`;
            d.add({ command: line, stdout: "", stderr: key, detail: checked.detail, exitCode: -1, outcome: "refused", truncated: false });
            return key;
        }
        d.add({ command: line, stdout: "", stderr: "", exitCode: -1, outcome: "running", truncated: false });
        runner.command = checked.argv;
        // A missing program ends at once without `finished`.
        runner.recheck();
        if (!runner.run()) {
            const key = runner.status === "unavailable" ? "launcher.cmd.unavailable" : "launcher.cmd.failedToStart";
            d.finishLast({ outcome: runner.status === "unavailable" ? "unavailable" : "failed", stderr: key });
            return key;
        }
        return "";
    }

    function cancel() {
        runner.cancel();
    }

    QtObject {
        id: d

        property var entries: []
        property var history: []

        function add(entry: var) {
            d.entries = d.entries.concat([entry]).slice(-20);
        }

        function remember(line: string) {
            d.history = d.history.filter(h => h !== line).concat([line]).slice(-50);
        }

        function finishLast(changes: var) {
            if (d.entries.length === 0)
                return;
            const last = Object.assign({}, d.entries[d.entries.length - 1], changes);
            d.entries = d.entries.slice(0, -1).concat([last]);
        }
    }

    CommandRunner {
        id: runner

        label: "command mode"
        timeoutMs: Logic.TIMEOUT_MS
        maxOutputChars: Logic.MAX_OUTPUT
        onStatusChanged: {
            if (runner.status === "unavailable" && d.entries.length > 0 && d.entries[d.entries.length - 1].outcome === "running")
                d.finishLast({ outcome: "unavailable", stderr: "launcher.cmd.unavailable" });
        }
        onFinished: result => d.finishLast({
            stdout: Logic.plain(result.stdout),
            stderr: Logic.plain(result.stderr),
            exitCode: result.exitCode,
            outcome: result.outcome,
            truncated: result.truncated
        })
    }

    IpcHandler {
        target: "commands"

        function run(line: string): string {
            const error = root.run(line);
            return error === "" ? "ok" : error;
        }

        function cancel(): string {
            root.cancel();
            return "ok";
        }

        function entries(): string {
            return JSON.stringify(root.entries);
        }
    }
}
