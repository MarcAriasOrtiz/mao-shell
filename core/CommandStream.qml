import Quickshell
import Quickshell.Io
import QtQuick
import "commandLogic.js" as Logic

// Keeps one long-running external command alive for a service and delivers
// its output line by line (DESIGN_PATTERNS.md §9). For event sources such as
// `ip monitor`; short commands use CommandRunner.
//
//   CommandStream {
//       command: ["ip", "monitor", "address"]
//       enabled: true
//       onLine: text => refresh()
//   }
//
// - The command is an argument array, validated like CommandRunner's.
// - The program is looked up once; when it is missing, status becomes
//   "unavailable" and nothing is retried until recheck().
// - While enabled, a command that exits is restarted after a delay that
//   doubles with each quick exit (restartDelayMs up to maxRestartDelayMs). A
//   run that lasted stableMs resets the delay.
// - Lines are cut at maxLineChars. Output is never logged, only the exit status.
Scope {
    id: root

    property var command: []
    property bool enabled: false
    property int maxLineChars: 4096
    property int restartDelayMs: 1000
    property int maxRestartDelayMs: 300000
    property int stableMs: 10000
    property string label: Array.isArray(root.command) && root.command.length > 0 ? String(root.command[0]) : "command"

    // "stopped", "running", "restarting", "unavailable" (program missing) or
    // "error" (invalid command).
    readonly property string status: d.status
    readonly property string errorString: d.errorString
    readonly property int restarts: d.restarts

    // Emitted each time the command (re)starts, so a service can re-read the
    // state it may have missed meanwhile.
    signal started
    signal line(string text)

    function recheck() {
        d.available = null;
        if (d.status === "unavailable")
            d.status = "stopped";
        d.update();
    }

    onEnabledChanged: d.update()
    onCommandChanged: {
        d.available = null;
        d.failures = 0;
        if (proc.running) {
            d.replacing = true;  // restarted with the new command on exit
            proc.running = false;
        } else
            d.update();
    }
    Component.onCompleted: {
        d.completed = true;
        d.update();
    }

    QtObject {
        id: d

        property string status: "stopped"
        property string errorString: ""
        property var available: null
        property bool probing: false
        property int failures: 0
        property int restarts: 0
        property real startedAt: 0
        property string lastLogged: ""
        property bool replacing: false
        // Property changes during creation arrive in any order; act after it.
        property bool completed: false

        function update() {
            if (!d.completed)
                return;
            if (!root.enabled) {
                retry.stop();
                if (proc.running)
                    proc.running = false;
                else if (d.status !== "unavailable" && d.status !== "error")
                    d.status = "stopped";
                return;
            }
            if (proc.running || d.probing || retry.running || d.status === "unavailable")
                return;
            const invalid = Logic.validateCommand(root.command);
            if (invalid !== "") {
                if (d.errorString !== invalid)
                    console.warn(log, `${root.label}: ${invalid}`);
                d.errorString = invalid;
                d.status = "error";
                return;
            }
            d.errorString = "";
            if (d.available === null) {
                d.probing = true;
                probe.command = ["sh", "-c", "command -v -- \"$1\" >/dev/null 2>&1", "sh", root.command[0]];
                probe.running = true;
                return;
            }
            d.status = "running";
            d.startedAt = Date.now();
            proc.command = root.command.slice();
            proc.running = true;
            root.started();
        }
    }

    Process {
        id: probe

        onExited: (exitCode, exitStatus) => {
            d.probing = false;
            d.available = exitCode === 0 && exitStatus === 0;
            if (!d.available) {
                d.status = "unavailable";
                d.errorString = `"${root.command[0]}" is not installed or not executable`;
                console.info(log, `${root.label}: ${d.errorString}`);
                return;
            }
            d.update();
        }
    }

    Process {
        id: proc

        stdout: SplitParser {
            onRead: data => root.line(Logic.bounded(data, root.maxLineChars).text)
        }

        onExited: (exitCode, exitStatus) => {
            if (!root.enabled || d.replacing) {
                d.replacing = false;
                d.status = "stopped";
                d.update();
                return;
            }
            const quick = Date.now() - d.startedAt < root.stableMs;
            d.failures = quick ? d.failures + 1 : 0;
            const detail = `exited (status ${exitCode})`;
            if (detail !== d.lastLogged)
                console.warn(log, `${root.label}: ${detail}, restarting`);
            d.lastLogged = detail;
            d.restarts++;
            d.status = "restarting";
            retry.interval = Logic.nextDelay(root.restartDelayMs, Math.max(0, d.failures - 1), root.maxRestartDelayMs);
            retry.restart();
        }
    }

    Timer {
        id: retry

        onTriggered: {
            d.status = "stopped";
            d.update();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.core.command"
        defaultLogLevel: LoggingCategory.Info
    }

    Component.onDestruction: {
        if (proc.running)
            proc.running = false;
    }
}
