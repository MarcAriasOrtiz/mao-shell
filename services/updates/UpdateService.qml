pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.applications
import qs.services.config
import "updatesLogic.js" as Logic

// Pending package updates (COMPONENT_SPECS.md §17), without root and never
// installing anything:
//   - official repositories: `checkupdates` (pacman-contrib), which syncs a
//     temporary copy of the databases and leaves the system's alone;
//   - AUR: `yay -Qua`.
// Both run through CommandRunner with a 2-minute timeout, every three hours.
//
//   - official / aur: { status, count, packages: [{ name, from, to, ageHours }],
//     checkedAt }. status is "unknown" (never checked), "ok", "failed" (the
//     last check failed; packages keep the last valid result) or
//     "unavailable" (the tool is not installed). ageHours is yay's age of the
//     AUR package (time since it was last modified on the AUR), else null:
//     official packages get no age rather than a guessed one.
//   - count: distinct packages across both sources. checkFailed: whether a
//     source failed in the last check (the indicator's red state).
//   - lastCheck, nextCheck: ms since the epoch (0 when unknown). checking.
//   - check(): checks now; false while a check is running.
//
//   - openTerminal(): opens the detected terminal for a manual update (yay, or
//     pacman without it). openError: "" or the translation key of why it could
//     not. The process is detached, so a shell restart never stops an update.
//
// pacman's log is watched, so an update made anywhere is followed by a check
// once it has been quiet for settleMs.
//
// The last result is cached in $XDG_CACHE_HOME/mao-shell/updates.json, so a
// restart does not check again before it is due. A failed check is retried
// after 15 minutes, doubling up to three hours.
//
// Status: "initializing" until the cache is read, "ready", or "unavailable"
// when neither tool is installed.
//
// IPC: `qs ipc call updates snapshot` (JSON), `check`, `openTerminal`.
Singleton {
    id: root

    readonly property string cachePath: `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/mao-shell/updates.json`

    readonly property string status: !d.cacheRead ? "initializing"
        : d.officialStatus === "unavailable" && d.aurStatus === "unavailable" ? "unavailable" : "ready"
    readonly property var official: d.source(d.officialStatus, d.official)
    readonly property var aur: d.source(d.aurStatus, d.aur)
    readonly property int count: Logic.total(d.official.packages, d.aur.packages)
    readonly property bool checkFailed: d.officialStatus === "failed" || d.aurStatus === "failed"
    readonly property bool checking: d.pending > 0
    readonly property real lastCheck: d.lastCheck
    readonly property real nextCheck: d.lastCheck > 0 ? Logic.nextDue(d.lastCheck, d.failures) : 0

    readonly property string openError: d.openError
    readonly property string pacmanLog: Quickshell.env("MAO_SHELL_PACMAN_LOG") || "/var/log/pacman.log"
    readonly property int settleMs: 15000

    function openTerminal(): string {
        d.openError = ApplicationService.runInTerminal(Logic.terminalCommand(TranslationService.tr("updates.close")));
        if (d.openError !== "")
            console.warn(log, "terminal not opened");
        return d.openError;
    }

    function check(): bool {
        if (root.checking) {
            console.debug(log, "check already running");
            return false;
        }
        schedule.stop();
        // The tools are looked up again on every check (one `sh` each), so one
        // installed or removed since the last check is noticed.
        officialRunner.recheck();
        aurRunner.recheck();
        d.pending = 2;
        d.anyFailed = false;
        d.start(officialRunner, "official");
        d.start(aurRunner, "aur");
        return true;
    }

    QtObject {
        id: d

        property bool cacheRead: false
        property string openError: ""
        property int pending: 0
        property bool anyFailed: false
        property real lastCheck: 0
        property int failures: 0
        property var official: ({ packages: [], checkedAt: null })
        property var aur: ({ packages: [], checkedAt: null })
        property string officialStatus: "unknown"
        property string aurStatus: "unknown"

        function source(status: string, data: var): var {
            return { status: status, count: data.packages.length, packages: data.packages, checkedAt: data.checkedAt };
        }

        function start(runner: CommandRunner, name: string) {
            if (!runner.run()) {
                if (runner.status === "unavailable")
                    d.finish(name, null);
                // Otherwise the program lookup is in progress: finish() comes
                // from onFinished or from the runner becoming unavailable.
            }
        }

        // result: null when the tool is unavailable, else Logic.sourceResult.
        function finish(name: string, result: var) {
            if (d.pending === 0)
                return;
            const now = Date.now();
            const status = result === null ? "unavailable" : result.ok ? "ok" : "failed";
            if (name === "official") {
                d.officialStatus = status;
                if (result?.ok)
                    d.official = { packages: result.packages, checkedAt: now };
            } else {
                d.aurStatus = status;
                if (result?.ok)
                    d.aur = { packages: result.packages, checkedAt: now };
            }
            if (status === "failed") {
                d.anyFailed = true;
                console.warn(log, `${name} check failed: ${result.reason}`);
            } else if (status === "ok") {
                console.info(log, `${name}: ${result.packages.length} updates`);
            }
            d.pending--;
            if (d.pending === 0)
                d.done();
        }

        function done() {
            d.lastCheck = Date.now();
            d.failures = d.anyFailed ? d.failures + 1 : 0;
            cacheFile.setText(Logic.serializeCache({
                lastCheck: d.lastCheck,
                failures: d.failures,
                official: Object.assign({}, d.official, { status: d.officialStatus }),
                aur: Object.assign({}, d.aur, { status: d.aurStatus })
            }));
            d.reschedule();
        }

        function reschedule() {
            const due = Logic.nextDue(d.lastCheck, d.failures);
            schedule.interval = Math.max(Logic.STARTUP_DELAY_MS, due - Date.now());
            schedule.restart();
            console.debug(log, `next check in ${Math.round(schedule.interval / 60000)} min`);
        }

        function loadCache(text: string) {
            const cache = Logic.parseCache(text);
            if (cache === null) {
                console.warn(log, `ignoring invalid cache ${root.cachePath}`);
            } else {
                d.lastCheck = cache.lastCheck;
                d.failures = cache.failures;
                d.official = cache.official;
                d.aur = cache.aur;
                d.officialStatus = cache.official.status;
                d.aurStatus = cache.aur.status;
            }
            d.cacheRead = true;
            d.reschedule();
        }
    }

    CommandRunner {
        id: officialRunner

        label: "checkupdates"
        command: ["checkupdates", "--nocolor"]
        timeoutMs: 120000
        onFinished: result => d.finish("official", Logic.sourceResult("official", result))
        onStatusChanged: {
            if (officialRunner.status === "unavailable")
                d.finish("official", null);
        }
    }

    CommandRunner {
        id: aurRunner

        label: "yay"
        command: ["yay", "-Qua", "--color", "never"]
        timeoutMs: 120000
        onFinished: result => d.finish("aur", Logic.sourceResult("aur", result))
        onStatusChanged: {
            if (aurRunner.status === "unavailable")
                d.finish("aur", null);
        }
    }

    Timer {
        id: schedule

        onTriggered: root.check()
    }

    // Only watched, never read.
    FileView {
        path: root.pacmanLog
        preload: false
        printErrors: false
        watchChanges: true
        onFileChanged: settle.restart()
    }

    Timer {
        id: settle

        interval: root.settleMs
        onTriggered: {
            // The running check may have read the old state.
            if (!root.check())
                settle.restart();
        }
    }

    FileView {
        id: cacheFile

        path: root.cachePath
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (!d.cacheRead)
                d.loadCache(text());
        }
        onLoadFailed: err => {
            if (err !== FileViewError.FileNotFound)
                console.warn(log, `cannot read ${root.cachePath}: ${FileViewError.toString(err)}`);
            if (!d.cacheRead) {
                d.cacheRead = true;
                d.reschedule();
            }
        }
        onSaveFailed: err => console.warn(log, `cannot write ${root.cachePath}: ${FileViewError.toString(err)}`)
    }

    onStatusChanged: console.info(log, `status ${root.status}`)
    onCountChanged: console.debug(log, `pending updates: ${root.count}`)

    LoggingCategory {
        id: log
        name: "mao.services.updates"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "updates"

        function snapshot(): string {
            return JSON.stringify({
                status: root.status,
                count: root.count,
                checkFailed: root.checkFailed,
                checking: root.checking,
                lastCheck: root.lastCheck,
                nextCheck: root.nextCheck,
                official: root.official,
                aur: root.aur
            });
        }

        function openTerminal(): string {
            const error = root.openTerminal();
            return error === "" ? "ok" : `error: ${error}`;
        }

        function check(): string {
            return root.check() ? "started" : "error: a check is already running";
        }
    }
}
