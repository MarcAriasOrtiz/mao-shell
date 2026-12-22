pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.services.config
import "usageLogic.js" as Logic

// Usage statistics (COMPONENT_SPECS.md §33, P5-020): how many times each
// application was launched, each action run and each panel opened, and how
// long each application was in use, kept only on this computer in
// $XDG_STATE_HOME/mao-shell/statistics.json (usageLogic.js). Nothing is ever
// sent anywhere.
//
// Screen time: an application is in use while its window has the focus
// (ToplevelManager.activeToplevel) and the user is not idle (IdleMonitor,
// IDLE_SECONDS, idle inhibitors respected, so a playing video counts). The
// time is added when the focus or idleness changes and every minute, each
// stretch capped (usageLogic.MAX_STRETCH) so a suspend is not counted. The
// session is logind's (its Timestamp, read once with busctl); without logind,
// the shell's own start. Break time: while `resting` (set by LockService
// while mao-shell's lock screen is up), the time goes to rest instead of an
// application, with the same stretches and cap.
//
//   - record(kind, id): one use, kind "app", "action" or "panel"; nothing is
//     recorded while `usage.enabled` is off. Called by ApplicationService,
//     ActionService and PanelService (this service imports none of them).
//   - top(kind, period, max): [{ id, count }] for "session", "7", "30" or
//     "all"; kind "time" gives seconds. sum(kind, period) adds them up.
//   - sessionStart: when the session began (ms), 0 while unknown.
//   - durationText(seconds, short): a duration in the user's language.
//   - clear(): forgets everything and emits cleared(), so ApplicationService
//     forgets the launcher's own counts too.
//
// Writes are batched: a few seconds after a count, a few minutes after time
// alone, and when the shell stops. IPC: `qs ipc call usage status`,
// `top <kind> <period>`, `clear`; with MAO_SHELL_TEST_USAGE=1, `testFocus
// <appId>` stands in for the focused window ("" for none).
Singleton {
    id: root

    readonly property bool enabled: ConfigService.values.usage?.enabled ?? true
    readonly property string path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/mao-shell/statistics.json`
    readonly property string status: d.read ? "ready" : "initializing"
    // Changes on every record and clear, for bindings that show the counts.
    readonly property int revision: d.revision
    readonly property real sessionStart: d.data.session.start
    readonly property int idleSeconds: 300
    // The screen is locked: a break (LockService sets it).
    property bool resting: false
    // The application in use now, "" when none (no focus, idle, locked, or off).
    readonly property string inUse: root.enabled && d.read && !root.resting && !idle.isIdle ? (d.testApp ?? (ToplevelManager.activeToplevel?.appId ?? "")) : ""
    readonly property bool onBreak: root.enabled && d.read && root.resting

    onInUseChanged: d.flushTime()
    onOnBreakChanged: d.flushTime()

    signal cleared()

    function record(kind: string, id: string) {
        if (!root.enabled || !d.read)
            return;
        const next = Logic.record(d.data, kind, id, Logic.dayKey(new Date()));
        if (next === d.data)
            return;
        d.data = next;
        d.revision++;
        saveTimer.interval = 5000;
        saveTimer.restart();
    }

    function top(kind: string, period: string, max: int): var {
        return Logic.top(d.data, kind, period, Logic.dayKey(new Date()), max);
    }

    function sum(kind: string, period: string): int {
        return Logic.sum(d.data, kind, period, Logic.dayKey(new Date()));
    }

    // "2 h 5 min", "12 min" or "less than a minute"; `short` for the bar:
    // "2 h 5 m", "12 m", "0 m".
    function durationText(seconds: real, short: bool): string {
        const t = Logic.duration(seconds);
        const kind = short ? "short." : "";
        if (t.hours > 0)
            return TranslationService.tr(`usage.${kind}hoursMinutes`, { hours: t.hours, minutes: t.minutes });
        if (t.minutes > 0 || short)
            return TranslationService.tr(`usage.${kind}minutes`, { minutes: t.minutes });
        return TranslationService.tr("usage.underMinute");
    }

    // A duration in at most two digits, "30m" or "1,5h" (usageLogic.compactDuration).
    function compactText(seconds: real): string {
        const t = Logic.compactDuration(seconds);
        const amount = Number.isInteger(t.amount) ? String(t.amount) : t.amount.toLocaleString(TranslationService.locale, "f", 1);
        return TranslationService.tr(`usage.compact.${t.unit === "h" ? "hours" : "minutes"}`, { n: amount });
    }

    function clear() {
        const session = d.data.session;
        d.data = Logic.startSession(Logic.empty(), session.key, session.start);
        d.revision++;
        saveTimer.stop();
        d.save();
        console.info(log, "statistics cleared");
        root.cleared();
    }

    QtObject {
        id: d

        property var data: Logic.empty()
        property bool read: false
        property int revision: 0
        property var testApp: null
        // The application whose time is running (or a break), and since when (ms).
        property string timing: ""
        property bool breakRunning: false
        property real since: 0
        // The session to start once the file is read: { key, start }.
        property var session: null

        function save() {
            file.setText(Logic.serialize(d.data));
        }

        // Adds the time of the stretch that ends now, and starts the next.
        function flushTime() {
            const now = Date.now();
            const seconds = Math.round((now - d.since) / 1000);
            if ((d.timing !== "" || d.breakRunning) && seconds >= 1) {
                const capped = Math.min(seconds, Logic.MAX_STRETCH), today = Logic.dayKey(new Date());
                const next = d.breakRunning ? Logic.addRest(d.data, capped, today) : Logic.addTime(d.data, d.timing, capped, today);
                if (next !== d.data) {
                    d.data = next;
                    d.revision++;
                    if (!saveTimer.running)
                        saveTimer.start();
                }
            }
            d.timing = root.inUse;
            d.breakRunning = root.onBreak;
            d.since = now;
        }

        function startSession() {
            if (d.session === null || !d.read)
                return;
            d.data = Logic.startSession(d.data, d.session.key, d.session.start);
            d.revision++;
        }
    }

    IdleMonitor {
        id: idle

        enabled: (Quickshell.env("WAYLAND_DISPLAY") || "") !== ""
        timeout: root.idleSeconds
        respectInhibitors: true
    }

    // The time of a long stretch is added every minute.
    Timer {
        interval: 60000
        repeat: true
        running: root.inUse !== "" || root.onBreak
        onTriggered: d.flushTime()
    }

    // When the session began: logind's session Timestamp (microseconds).
    CommandRunner {
        id: sessionRunner

        label: "session start"
        timeoutMs: 5000
        command: ["busctl", "--system", "get-property", "org.freedesktop.login1", "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session", "Timestamp"]
        onFinished: result => {
            const m = result.outcome === "ok" ? /^t (\d{1,20})\s*$/.exec(result.stdout) : null;
            if (m !== null) {
                d.session = { key: m[1], start: Math.floor(Number(m[1]) / 1000) };
            } else {
                console.info(log, "no logind session start; the session is the shell's own");
                d.session = { key: `shell-${Date.now()}`, start: Date.now() };
            }
            d.startSession();
        }
    }

    Component.onCompleted: sessionRunner.run()

    // Counts are written a few seconds after the last one; time alone, a few
    // minutes after it started running (record() restarts it shorter).
    Timer {
        id: saveTimer

        interval: 180000
        onTriggered: {
            saveTimer.interval = 180000;
            d.save();
        }
    }

    Component.onDestruction: {
        d.flushTime();
        if (saveTimer.running)
            d.save();
    }

    FileView {
        id: file

        path: root.path
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (d.read)
                return;
            const parsed = Logic.parse(file.text(), Logic.dayKey(new Date()));
            if (!parsed.ok)
                console.warn(log, `ignoring invalid statistics file ${root.path}`);
            d.data = parsed.data;
            d.read = true;
            d.revision++;
            d.startSession();
        }
        onLoadFailed: err => {
            if (err !== FileViewError.FileNotFound)
                console.warn(log, `cannot read ${root.path}: ${FileViewError.toString(err)}`);
            d.read = true;
            d.startSession();
        }
        onSaveFailed: err => console.warn(log, `cannot write ${root.path}: ${FileViewError.toString(err)}`)
    }

    IpcHandler {
        target: "usage"

        function status(): string {
            return JSON.stringify({ enabled: root.enabled, status: root.status, days: Object.keys(d.data.days).length,
                session: d.data.session.key !== "", sessionStart: root.sessionStart, inUse: root.inUse, onBreak: root.onBreak });
        }

        function top(kind: string, period: string): string {
            return JSON.stringify(root.top(kind, period, 20));
        }

        function clear(): string {
            root.clear();
            return "ok";
        }

        // Adds the running time and writes now (tests).
        function flush(): string {
            d.flushTime();
            saveTimer.stop();
            d.save();
            return "ok";
        }

        function testRest(on: bool): string {
            if ((Quickshell.env("MAO_SHELL_TEST_USAGE") || "") !== "1")
                return "refused";
            root.resting = on;
            return "ok";
        }

        function testFocus(appId: string): string {
            if ((Quickshell.env("MAO_SHELL_TEST_USAGE") || "") !== "1")
                return "refused";
            d.testApp = appId;
            return "ok";
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.usage"
        defaultLogLevel: LoggingCategory.Info
    }
}
