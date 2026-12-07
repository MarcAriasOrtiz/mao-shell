pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services.config
import "timerLogic.js" as Logic

// Countdown timer and stopwatch (P5-022, COMPONENT_SPECS.md §16.2).
//
// Both are measured from the system clock, so they keep counting while the
// panel is closed or the computer sleeps; a tick (TICK_MS) only runs while one
// of them runs, to update what is shown and to end the timer. When the timer
// ends it sends one notification (notify-send) and plays the freedesktop
// alarm sound (pw-play, setting `timer.sound`); a missing tool only skips its
// part, with a log line. Nothing survives a restart of the shell.
//
// Timer: timerState is "idle" (set with setTimer), "running", "paused" or
// "finished" (until reset or started again); timerLeft counts down from
// timerDuration in seconds.
// Stopwatch: stopwatchState is "idle", "running" or "paused"; stopwatchMs.
Singleton {
    id: root

    // Tenths for the stopwatch's display, else whole seconds are enough.
    readonly property int tickMs: d.watchState === "running" ? 100 : 250

    readonly property string timerState: d.timerState
    readonly property int timerDuration: d.duration
    readonly property int timerLeft: d.timerState === "running" ? Logic.secondsLeft(d.endAt, d.now)
        : d.timerState === "paused" ? d.pausedLeft
        : d.timerState === "finished" ? 0 : d.duration
    readonly property bool timerActive: d.timerState === "running" || d.timerState === "paused"

    readonly property string stopwatchState: d.watchState
    readonly property real stopwatchMs: Logic.elapsed(d.accumulated, d.startedAt, d.watchState === "running", d.now)

    // What the bars show: the running (or paused) timer's time left, else
    // the stopwatch's, or "".
    readonly property string shownTime: root.timerActive ? Logic.format(root.timerLeft)
        : d.watchState !== "idle" ? Logic.format(root.stopwatchMs / 1000) : ""

    readonly property bool sound: ConfigService.values.timer?.sound ?? true
    // The duration a new timer starts with (setting timer.defaultMinutes).
    readonly property int baseSeconds: Logic.clampSeconds((ConfigService.values.timer?.defaultMinutes ?? 5) * 60) || 300
    // The clock shows the timer joined to the hour (setting timer.withClock).
    readonly property bool withClock: ConfigService.values.timer?.withClock ?? false

    // A stopped timer follows a new default duration.
    onBaseSecondsChanged: {
        if (d.timerState === "idle")
            d.duration = root.baseSeconds;
    }

    readonly property var presets: Logic.PRESETS

    function format(seconds: real): string {
        return Logic.format(seconds);
    }

    // Sets the timer's duration (seconds); a running or paused timer starts
    // again from it.
    function setTimer(seconds: real) {
        d.duration = Logic.clampSeconds(seconds);
        if (d.timerState !== "idle")
            d.setTimerState("idle");
    }

    // Starts the timer from its duration; returns false without one.
    function startTimer(): bool {
        if (d.duration <= 0)
            return false;
        d.now = Date.now();
        d.endAt = d.now + d.duration * 1000;
        d.setTimerState("running");
        return true;
    }

    function pauseTimer() {
        if (d.timerState !== "running")
            return;
        d.now = Date.now();
        d.pausedLeft = Logic.secondsLeft(d.endAt, d.now);
        d.setTimerState("paused");
    }

    function resumeTimer() {
        if (d.timerState !== "paused")
            return;
        d.now = Date.now();
        d.endAt = d.now + d.pausedLeft * 1000;
        d.setTimerState("running");
    }

    // One click on a timer icon: starts it (again, once ended), pauses it or
    // resumes it.
    function toggleTimer() {
        if (d.timerState === "running")
            root.pauseTimer();
        else if (d.timerState === "paused")
            root.resumeTimer();
        else
            root.startTimer();
    }

    // Back to its duration, stopped.
    function resetTimer() {
        d.setTimerState("idle");
    }

    function startStopwatch() {
        if (d.watchState === "running")
            return;
        d.now = Date.now();
        d.startedAt = d.now;
        d.watchState = "running";
    }

    function pauseStopwatch() {
        if (d.watchState !== "running")
            return;
        d.now = Date.now();
        d.accumulated = Logic.elapsed(d.accumulated, d.startedAt, true, d.now);
        d.watchState = "paused";
    }

    function resetStopwatch() {
        d.accumulated = 0;
        d.watchState = "idle";
    }

    QtObject {
        id: d

        property int duration: root.baseSeconds
        property string timerState: "idle"
        property real endAt: 0
        property int pausedLeft: 0

        property string watchState: "idle"
        property real startedAt: 0
        property real accumulated: 0

        // The time the values above are measured at, updated by the tick.
        property real now: Date.now()

        function setTimerState(state) {
            if (state === d.timerState)
                return;
            console.debug(log, `timer: ${state}`);
            d.timerState = state;
        }

        function finish() {
            d.setTimerState("finished");
            console.info(log, `timer of ${Logic.format(d.duration)} ended`);
            notifier.command = Logic.notifyCommand(TranslationService.tr("timer.done"),
                TranslationService.tr("timer.doneBody", { time: Logic.format(d.duration) }));
            if (!notifier.run())
                console.warn(log, "could not send the timer notification");
            if (root.sound && !player.run())
                console.warn(log, "could not play the timer sound");
        }
    }

    Timer {
        interval: root.tickMs
        repeat: true
        running: d.timerState === "running" || d.watchState === "running"
        onTriggered: {
            d.now = Date.now();
            if (d.timerState === "running" && d.now >= d.endAt)
                d.finish();
        }
    }

    CommandRunner {
        id: notifier

        label: "timer notification"
        timeoutMs: 5000
    }

    CommandRunner {
        id: player

        label: "timer sound"
        command: Logic.soundCommand(Quickshell.env("MAO_SHELL_TIMER_SOUND") || Logic.SOUND_FILE)
        timeoutMs: 15000
    }

    LoggingCategory {
        id: log
        name: "mao.services.timer"
        defaultLogLevel: LoggingCategory.Info
    }

    // Command-line access:
    //   qs ipc call timer set 300; qs ipc call timer start; qs ipc call timer status
    IpcHandler {
        target: "timer"

        function status(): string {
            return JSON.stringify({
                timer: root.timerState, duration: root.timerDuration, left: root.timerLeft,
                stopwatch: root.stopwatchState, elapsedMs: Math.round(root.stopwatchMs), sound: root.sound
            });
        }

        function set(seconds: int): string {
            root.setTimer(seconds);
            return "ok";
        }

        function start(): string {
            return root.startTimer() ? "ok" : "no duration";
        }

        function toggle(): string {
            root.toggleTimer();
            return root.timerState;
        }

        function pause(): string {
            root.pauseTimer();
            return "ok";
        }

        function resume(): string {
            root.resumeTimer();
            return "ok";
        }

        function reset(): string {
            root.resetTimer();
            return "ok";
        }

        // "start", "pause" or "reset".
        function stopwatch(action: string): string {
            if (action === "start")
                root.startStopwatch();
            else if (action === "pause")
                root.pauseStopwatch();
            else if (action === "reset")
                root.resetStopwatch();
            else
                return "unknown action";
            return "ok";
        }
    }
}
