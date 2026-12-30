import Quickshell
import Quickshell.Io
import QtQuick
import "commandLogic.js" as Logic

// Runs one external command safely for a service (DESIGN_PATTERNS.md §9).
// Services own their runners; modules never run commands.
//
//   CommandRunner {
//       id: runner
//       command: ["nvidia-smi", "--query-gpu=utilization.gpu", "--format=csv,noheader,nounits"]
//       timeoutMs: 5000
//       onFinished: result => { if (result.outcome === "ok") parse(result.stdout); }
//   }
//   runner.run();
//
// - The command is an argument array, validated before running; it never
//   goes through a shell string.
// - One run at a time: run() returns false while a run is in progress.
// - A run longer than timeoutMs is stopped (SIGTERM, then SIGKILL after
//   killGraceMs) and finishes with outcome "timeout".
// - The program is looked up once with an argument-safe `command -v`. When it
//   is missing, status becomes "unavailable" and run() returns false without
//   retrying until recheck() is called or the program changes.
// - With `lines`, each line of stdout is also given at once (line signal), for a
//   long command that tells how it goes.
// - `input` is written to the program's stdin, which is then closed: for what must
//   not be an argument (arguments can be read by every program of the user) or is
//   too long for one. It is taken when run() is called.
// - Output is kept up to maxOutputChars per stream; only a bounded stderr
//   excerpt is logged, once per change of outcome.
Scope {
    id: root

    // Argument array: [program, arg1, ...].
    property var command: []
    property int timeoutMs: 10000
    property int killGraceMs: 2000
    property int maxOutputChars: 1048576
    // Name used in log lines, for example "gpu".
    property string label: Array.isArray(root.command) && root.command.length > 0 ? String(root.command[0]) : "command"

    // "idle", "running", "unavailable" (program missing) or "error" (invalid command).
    readonly property string status: d.status
    readonly property string errorString: d.errorString
    readonly property bool running: d.status === "running"
    // Outcome of the last finished run: "", "ok", "failed", "timeout" or "cancelled".
    readonly property string lastOutcome: d.lastOutcome

    property bool lines: false
    // Text, or null for none.
    property var input: null
    signal line(string text)

    // result: { outcome, exitCode, stdout, stderr, truncated }.
    signal finished(var result)

    // Starts a run. Returns false when it cannot start: already running,
    // invalid command or program unavailable.
    function run(): bool {
        if (d.status === "running" || d.probing) {
            console.debug(log, `${root.label}: already running, run ignored`);
            return false;
        }
        const invalid = Logic.validateCommand(root.command);
        if (invalid !== "") {
            d.setError(invalid);
            return false;
        }
        const program = root.command[0];
        if (d.checkedProgram !== program) {
            d.checkedProgram = program;
            d.available = null;
        }
        if (d.available === false)
            return false;
        d.errorString = "";
        d.pending = root.command.slice();
        d.pendingInput = typeof root.input === "string" ? root.input : null;
        if (d.available === null) {
            d.probing = true;
            probe.command = ["sh", "-c", "command -v -- \"$1\" >/dev/null 2>&1", "sh", program];
            probe.running = true;
        } else {
            d.start();
        }
        return true;
    }

    // Stops a run in progress; it finishes with outcome "cancelled".
    function cancel() {
        if (d.status !== "running")
            return;
        d.cancelled = true;
        d.stop();
    }

    // Forgets a missing program, so the next run() looks it up again (for
    // example after the user installed it).
    function recheck() {
        d.available = null;
        if (d.status === "unavailable")
            d.status = "idle";
    }

    QtObject {
        id: d

        property string status: "idle"
        property string errorString: ""
        property string lastOutcome: ""
        property string lastLoggedOutcome: ""
        // null: not checked yet.
        property var available: null
        property string checkedProgram: ""
        property bool probing: false
        property var pending: []
        property var pendingInput: null
        property bool timedOut: false
        property bool cancelled: false
        // With `lines`: what was given so far.
        property string read: ""

        function setError(message: string) {
            if (d.errorString !== message)
                console.warn(log, `${root.label}: ${message}`);
            d.errorString = message;
            d.status = "error";
        }

        function start() {
            d.timedOut = false;
            d.cancelled = false;
            d.read = "";
            d.status = "running";
            proc.command = d.pending;
            proc.stdinEnabled = d.pendingInput !== null;
            proc.running = true;
            timeout.restart();
        }

        function stop() {
            proc.running = false;
            kill.restart();
        }
    }

    Process {
        id: probe

        onExited: (exitCode, exitStatus) => {
            d.probing = false;
            d.available = exitCode === 0 && exitStatus === 0;
            if (d.available) {
                d.start();
            } else {
                d.pendingInput = null;
                d.status = "unavailable";
                d.errorString = `"${d.checkedProgram}" is not installed or not executable`;
                console.info(log, `${root.label}: ${d.errorString}`);
            }
        }
    }

    StdioCollector { id: out }

    SplitParser {
        id: splitter

        onRead: data => {
            // One more than kept, so that it shows as cut.
            if (d.read.length <= root.maxOutputChars)
                d.read += `${data}\n`;
            // Quickshell 0.3.2 gives an empty line together with the next one.
            for (const text of data.split("\n"))
                root.line(text);
        }
    }

    Process {
        id: proc

        stdout: root.lines ? splitter : out
        stderr: StdioCollector { id: err }

        onStarted: {
            if (d.pendingInput === null)
                return;
            proc.write(d.pendingInput);
            d.pendingInput = null;
            // Closes it.
            proc.stdinEnabled = false;
        }

        onExited: (exitCode, exitStatus) => {
            timeout.stop();
            kill.stop();
            const stdout = Logic.bounded(root.lines ? d.read : out.text, root.maxOutputChars);
            const stderr = Logic.bounded(err.text, root.maxOutputChars);
            const result = {
                outcome: Logic.outcome({ exitCode, exitStatus, timedOut: d.timedOut, cancelled: d.cancelled }),
                exitCode: exitCode,
                stdout: stdout.text,
                stderr: stderr.text,
                truncated: stdout.truncated || stderr.truncated
            };
            d.lastOutcome = result.outcome;
            d.status = "idle";
            const detail = result.outcome === "ok" || result.outcome === "cancelled" ? ""
                : `${result.outcome} (exit ${exitCode})${stderr.text.trim() !== "" ? `: ${Logic.excerpt(stderr.text)}` : ""}`;
            if (detail !== "" && result.outcome !== d.lastLoggedOutcome)
                console.warn(log, `${root.label}: ${detail}`);
            else
                console.debug(log, `${root.label}: ${result.outcome}`);
            d.lastLoggedOutcome = result.outcome;
            root.finished(result);
        }
    }

    Timer {
        id: timeout

        interval: Math.max(1, root.timeoutMs)
        onTriggered: {
            d.timedOut = true;
            d.stop();
        }
    }

    // A process that ignores SIGTERM is killed after the grace period.
    Timer {
        id: kill

        interval: Math.max(1, root.killGraceMs)
        onTriggered: {
            if (proc.running)
                proc.signal(9);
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
