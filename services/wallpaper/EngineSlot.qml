import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import "engineLogic.js" as Logic

// One run of linux-wallpaperengine, for EngineService (which keeps two, so
// the next background is on screen before the previous one goes).
//   launch(item, command, capture, still): starts it, once the run before
//   in this slot has ended; ready(still) when its first capture is made: it is
//   on screen; failed() when it ends or draws nothing before that; ended()
//   when it stops by itself afterwards. halt() stops it. paused freezes it.
Scope {
    id: root

    property bool paused: false
    readonly property string engine: d.job?.item.engine ?? ""
    readonly property bool shown: d.shown
    readonly property bool active: d.job !== null

    signal ready(var still)
    signal failed()
    signal ended()

    function launch(item: var, command: var, capture: string, still: string) {
        d.shown = false;
        d.job = { item: item, command: command, capture: capture, still: still };
        waiter.cancel();
        if (proc.running)
            d.end();
        else
            d.start();
    }

    function halt() {
        d.job = null;
        d.shown = false;
        waiter.cancel();
        if (proc.running)
            d.end();
    }

    onPausedChanged: d.freeze()

    QtObject {
        id: d

        // The run wanted (null: none), and the one the process is.
        property var job: null
        property var running: null
        property bool shown: false
        property bool frozen: false
        property string lastLine: ""

        function start() {
            d.running = d.job;
            d.lastLine = "";
            d.frozen = false;
            proc.command = d.job.command;
            proc.running = true;
            d.wait();
        }

        function wait() {
            // A cancelled wait finishes first (onFinished comes back here).
            if (waiter.running || d.running === null || d.running !== d.job || d.shown)
                return;
            waiter.job = d.job;
            waiter.command = ["sh", "-c", Logic.CAPTURE_SCRIPT, "sh", d.job.capture, d.job.still, `${d.job.item.dir}/project.json`, String(Logic.CAPTURE_WAIT)];
            waiter.run();
        }

        // Only once it is on screen: a frozen start would never be ready.
        function freeze() {
            if (!proc.running || !d.shown || d.frozen === root.paused)
                return;
            d.frozen = root.paused;
            proc.signal(root.paused ? 19 : 18);
        }

        function end() {
            // A stopped process does not see TERM.
            if (d.frozen)
                proc.signal(18);
            d.frozen = false;
            proc.running = false;
            kill.restart();
        }
    }

    Process {
        id: proc

        stderr: SplitParser {
            onRead: line => {
                if (line.trim() !== "")
                    d.lastLine = line.trim().slice(0, 200);
            }
        }
        onExited: (code, status) => {
            kill.stop();
            const job = d.running;
            d.running = null;
            if (d.job === null)
                return;
            if (job !== d.job) {
                // Another one was asked for meanwhile.
                Qt.callLater(() => {
                    if (d.job !== null && !proc.running)
                        d.start();
                });
                return;
            }
            console.warn(log, `background ${job.item.engine} ended by itself (exit ${code})${d.lastLine === "" ? "" : `: ${d.lastLine}`}`);
            const was = d.shown;
            d.job = null;
            d.shown = false;
            waiter.cancel();
            if (was)
                root.ended();
            else
                root.failed();
        }
    }

    Timer {
        id: kill

        interval: 3000
        onTriggered: proc.signal(9)
    }

    CommandRunner {
        id: waiter

        property var job: null

        label: "animated wallpaper capture"
        timeoutMs: Logic.CAPTURE_WAIT * 200
        onFinished: result => {
            const job = waiter.job;
            waiter.job = null;
            if (job === null || job !== d.job || d.running !== job) {
                Qt.callLater(d.wait);
                return;
            }
            const still = result.outcome === "ok" ? Logic.parseStill(result.stdout, job.still, job.item) : null;
            if (still === null) {
                console.warn(log, `background ${job.item.engine} drew nothing (${result.outcome})`);
                root.halt();
                root.failed();
                return;
            }
            d.shown = true;
            root.ready(still);
            d.freeze();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.engine"
        defaultLogLevel: LoggingCategory.Info
    }
}
