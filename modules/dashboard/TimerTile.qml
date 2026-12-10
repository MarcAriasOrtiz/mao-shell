pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.timer

// Dashboard tile (P5-024): the countdown timer or the stopwatch (option
// `mode`), from TimerService, which keeps counting while the panel is closed.
//   1×1  the time and start or pause;
//   2×1  a larger time with start or pause and reset beside it;
//   2×2  also the preset durations (timer) to start one at once.
DashboardBlock {
    id: root

    readonly property bool stopwatch: root.options.mode === "stopwatch"
    readonly property string runState: root.stopwatch ? TimerService.stopwatchState : TimerService.timerState
    readonly property bool running: root.runState === "running"
    readonly property string time: root.stopwatch ? TimerService.format(TimerService.stopwatchMs / 1000)
        : TimerService.format(root.runState === "idle" ? TimerService.timerDuration : TimerService.timerLeft)

    function toggle() {
        if (root.stopwatch) {
            if (root.running)
                TimerService.pauseStopwatch();
            else
                TimerService.startStopwatch();
        } else {
            TimerService.toggleTimer();
        }
    }

    function reset() {
        if (root.stopwatch)
            TimerService.resetStopwatch();
        else
            TimerService.resetTimer();
    }

    clickable: false
    icon: "timer"
    title: TranslationService.tr(root.stopwatch ? "timer.stopwatch" : "timer.timer")
    showHeader: !root.narrow

    Grid {
        width: parent.width
        // Wide: the buttons beside the time.
        columns: root.size === "wide" ? 2 : 1
        columnSpacing: ThemeService.spacingMd
        rowSpacing: ThemeService.spacingSm
        verticalItemAlignment: Grid.AlignVCenter

        TextLabel {
            width: root.size === "wide" ? parent.width - buttons.width - ThemeService.spacingMd : parent.width
            font.pixelSize: Math.round(ThemeService.textSizeXl * (root.narrow ? 1.3 : root.size === "large" ? 2.4 : 1.8))
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: ThemeService.textSize
            mono: true
            font.bold: root.running
            tone: root.runState === "paused" ? "muted" : "normal"
            text: root.time
        }

        Row {
            id: buttons

            spacing: 2

            IconButton {
                icon: root.running ? "pause" : "play"
                iconSize: "md"
                label: TranslationService.tr(root.running ? "timer.pause" : root.runState === "paused" ? "timer.resume" : "timer.start")
                onClicked: root.toggle()
            }

            IconButton {
                visible: !root.narrow
                icon: "refresh"
                iconSize: "md"
                enabled: root.runState !== "idle"
                label: TranslationService.tr("timer.reset")
                onClicked: root.reset()
            }
        }

        // 2×2 timer: start one of the presets at once.
        Flow {
            visible: root.size === "large" && !root.stopwatch
            width: root.width - 2 * ThemeService.spacingMd
            spacing: ThemeService.spacingSm

            Repeater {
                model: TimerService.presets

                ActionButton {
                    required property int modelData

                    text: TranslationService.tr("timer.minutes", { n: modelData })
                    onClicked: {
                        TimerService.setTimer(modelData * 60);
                        TimerService.startTimer();
                    }
                }
            }
        }
    }
}
