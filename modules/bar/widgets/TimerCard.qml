pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.indicators
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.timer

// Timer and stopwatch card of the clock panel (P5-022, COMPONENT_SPECS.md
// §16.2), on TimerService. The timer is set with presets or minute and second
// steps (buttons or the mouse wheel over the time) while it is not running.
// Every control is a button, reachable with Tab.
Column {
    id: root

    // "timer" or "stopwatch"; opens on the one that runs.
    property string view: TimerService.stopwatchState === "running" && !TimerService.timerActive ? "stopwatch" : "timer"
    readonly property bool editable: TimerService.timerState === "idle" || TimerService.timerState === "finished"
    readonly property real tenths: Math.floor(TimerService.stopwatchMs / 100) % 10

    width: Math.round(ThemeService.textSize * 17)
    spacing: ThemeService.spacing

    Row {
        spacing: ThemeService.spacingSm

        ActionButton {
            text: TranslationService.tr("timer.timer")
            emphasized: root.view === "timer"
            onClicked: root.view = "timer"
        }

        ActionButton {
            text: TranslationService.tr("timer.stopwatch")
            emphasized: root.view === "stopwatch"
            onClicked: root.view = "stopwatch"
        }
    }

    // --- Timer ----------------------------------------------------------------
    Column {
        visible: root.view === "timer"
        width: parent.width
        spacing: ThemeService.spacing

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: ThemeService.spacingSm

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.editable
                icon: "minus"
                iconSize: "normal"
                label: TranslationService.tr("timer.lessMinute")
                onClicked: TimerService.setTimer(TimerService.timerDuration - 60)
            }

            TextLabel {
                id: leftText

                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Math.round(ThemeService.textSizeXl * 1.6)
                mono: true
                tone: TimerService.timerState === "paused" ? "muted" : "normal"
                text: TimerService.format(TimerService.timerLeft)
                Accessible.name: TranslationService.tr("timer.left", { time: leftText.text })

                // The wheel sets minutes over the minutes and seconds over the seconds.
                WheelHandler {
                    enabled: root.editable
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const step = (event.angleDelta.y > 0 ? 1 : -1) * (point.position.x < leftText.width * 0.5 ? 60 : 5);
                        TimerService.setTimer(TimerService.timerDuration + step);
                    }
                }
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.editable
                icon: "plus"
                iconSize: "normal"
                label: TranslationService.tr("timer.moreMinute")
                onClicked: TimerService.setTimer(TimerService.timerDuration + 60)
            }
        }

        Meter {
            width: parent.width
            value: TimerService.timerDuration > 0 ? 1 - TimerService.timerLeft / TimerService.timerDuration : 0
            highAt: 2
            label: TranslationService.tr("timer.progress")
        }

        Flow {
            width: parent.width
            spacing: ThemeService.spacingSm
            visible: root.editable

            Repeater {
                model: TimerService.presets

                ActionButton {
                    required property int modelData

                    text: TranslationService.tr("timer.minutes", { n: modelData / 60 })
                    onClicked: TimerService.setTimer(modelData)
                }
            }
        }

        Row {
            spacing: ThemeService.spacingSm

            ActionButton {
                emphasized: true
                enabled: TimerService.timerDuration > 0
                text: TranslationService.tr(TimerService.timerState === "running" ? "timer.pause"
                    : TimerService.timerState === "paused" ? "timer.resume" : "timer.start")
                onClicked: {
                    if (TimerService.timerState === "running")
                        TimerService.pauseTimer();
                    else if (TimerService.timerState === "paused")
                        TimerService.resumeTimer();
                    else
                        TimerService.startTimer();
                }
            }

            ActionButton {
                enabled: TimerService.timerState !== "idle"
                text: TranslationService.tr("timer.reset")
                onClicked: TimerService.resetTimer()
            }
        }

        TextLabel {
            visible: TimerService.timerState === "finished"
            tone: "muted"
            text: TranslationService.tr("timer.done")
        }
    }

    // --- Stopwatch ------------------------------------------------------------
    Column {
        visible: root.view === "stopwatch"
        width: parent.width
        spacing: ThemeService.spacing

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Math.round(ThemeService.textSizeXl * 1.6)
            mono: true
            tone: TimerService.stopwatchState === "paused" ? "muted" : "normal"
            text: `${TimerService.format(TimerService.stopwatchMs / 1000)}${TranslationService.locale.decimalPoint}${root.tenths}`
        }

        Row {
            spacing: ThemeService.spacingSm

            ActionButton {
                emphasized: true
                text: TranslationService.tr(TimerService.stopwatchState === "running" ? "timer.pause"
                    : TimerService.stopwatchState === "paused" ? "timer.resume" : "timer.start")
                onClicked: {
                    if (TimerService.stopwatchState === "running")
                        TimerService.pauseStopwatch();
                    else
                        TimerService.startStopwatch();
                }
            }

            ActionButton {
                enabled: TimerService.stopwatchState !== "idle"
                text: TranslationService.tr("timer.reset")
                onClicked: TimerService.resetStopwatch()
            }
        }
    }
}
