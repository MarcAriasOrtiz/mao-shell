import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Test module for CommandRunner (P3-002), driven by
// tests/integration/command-runner.sh through IPC:
//   qs ipc call commandprobe run <case>     -> "started" or "rejected"
//   qs ipc call commandprobe result <case>  -> JSON { status, outcome, exitCode, stdout, stderr, runs }
// Cases: ok, fail, slow (times out), stubborn (ignores SIGTERM), missing, invalid,
// input (stdin and lines: stdout is each line in brackets).
Scope {
    id: root

    property var screenScope: null

    readonly property var runners: ({
        ok: ok,
        fail: fail,
        slow: slow,
        stubborn: stubborn,
        missing: missing,
        invalid: invalid,
        input: input
    })

    component ProbeRunner: CommandRunner {
        property var last: null
        property int runs: 0
        onFinished: result => {
            last = result;
            runs++;
        }
    }

    ProbeRunner { id: ok; command: ["echo", "hello"] }
    ProbeRunner { id: fail; command: ["sh", "-c", "echo boom >&2; exit 3"] }
    ProbeRunner { id: slow; command: ["sleep", "30"]; timeoutMs: 500 }
    ProbeRunner { id: stubborn; command: ["sh", "-c", "trap '' TERM; sleep 30"]; timeoutMs: 300; killGraceMs: 300 }
    ProbeRunner { id: missing; command: ["mao-shell-no-such-binary", "--version"] }
    ProbeRunner { id: invalid; command: ["../relative", "x"] }

    ProbeRunner {
        id: input

        property string seen: ""

        command: ["cat"]
        input: "one\n\ntwo ñ $(id)\n"
        lines: true
        onLine: text => seen += `[${text}]`
        onFinished: result => last = Object.assign({}, result, { stdout: seen })
    }

    IpcHandler {
        target: "commandprobe"

        function run(name: string): string {
            const runner = root.runners[name];
            if (!runner)
                return "error: unknown case";
            return runner.run() ? "started" : "rejected";
        }

        function cancel(name: string): string {
            const runner = root.runners[name];
            if (!runner)
                return "error: unknown case";
            runner.cancel();
            return "ok";
        }

        function result(name: string): string {
            const runner = root.runners[name];
            if (!runner)
                return "error: unknown case";
            return JSON.stringify({
                status: runner.status,
                outcome: runner.lastOutcome,
                exitCode: runner.last?.exitCode ?? null,
                stdout: runner.last?.stdout ?? "",
                stderr: runner.last?.stderr ?? "",
                runs: runner.runs
            });
        }
    }
}
