import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Test module for CommandStream (P3-012), driven by
// tests/integration/command-stream.sh through IPC:
//   qs ipc call streamprobe enable <case> <true|false>
//   qs ipc call streamprobe state <case>  -> JSON { status, restarts, starts, lines }
// Cases: lines (prints lines, one too long, then waits), flap (exits at
// once), missing (no such program), invalid (empty command).
Scope {
    id: root

    property var screenScope: null

    readonly property var streams: ({
        lines: lines,
        flap: flap,
        missing: missing,
        invalid: invalid
    })

    component ProbeStream: CommandStream {
        property var received: []
        property int starts: 0
        onStarted: starts++
        onLine: text => received = received.concat([text])
    }

    ProbeStream {
        id: lines
        command: ["sh", "-c", "printf 'first\\nsecond\\n'; printf '%0200d\\n' 0; exec sleep 60"]
        maxLineChars: 100
    }

    ProbeStream {
        id: flap
        command: ["sh", "-c", "exit 1"]
        restartDelayMs: 200
        maxRestartDelayMs: 800
    }

    ProbeStream {
        id: missing
        command: ["mao-shell-no-such-program"]
    }

    ProbeStream {
        id: invalid
        command: []
    }

    IpcHandler {
        target: "streamprobe"

        function enable(name: string, on: bool): string {
            const s = root.streams[name];
            if (!s)
                return "unknown";
            s.enabled = on;
            return "ok";
        }

        function state(name: string): string {
            const s = root.streams[name];
            if (!s)
                return "{}";
            return JSON.stringify({ status: s.status, restarts: s.restarts, starts: s.starts, lines: s.received.map(l => l.length > 20 ? `${l.length} chars` : l) });
        }
    }
}
