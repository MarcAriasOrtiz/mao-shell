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

    centerContent: true

    // The time as large as the room allows (mono digits are about 0.62 em
    // wide), centred with its buttons.
    Grid {
        id: layout

        readonly property bool beside: root.size === "wide"
        readonly property real room: layout.beside ? root.areaWidth - buttons.width - ThemeService.spacingMd : root.areaWidth

        anchors.horizontalCenter: parent.horizontalCenter
        columns: layout.beside ? 2 : 1
        columnSpacing: ThemeService.spacingMd
        rowSpacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        TextLabel {
            font.pixelSize: Math.round(Math.min(layout.room / (Math.max(1, root.time.length) * 0.62),
                ThemeService.textSizeXl * (root.narrow ? 1.6 : root.size === "large" ? 3.4 : 2.2)))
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
        Row {
            visible: root.size === "large" && !root.stopwatch
            spacing: ThemeService.spacingSm

            Repeater {
                model: TimerService.presets

                ActionButton {
                    required property int modelData

                    // Presets are in seconds.
                    text: TranslationService.tr("timer.minutes", { n: modelData / 60 })
                    onClicked: {
                        TimerService.setTimer(modelData);
                        TimerService.startTimer();
                    }
                }
            }
        }
    }
}
