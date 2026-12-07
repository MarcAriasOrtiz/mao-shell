pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.timer

// The timer in a bar (P5-022): its icon and, while the timer or the stopwatch
// runs or is paused, its time on a pill of the palette's accent (user
// request 2026-12-07: it follows the wallpaper's colours; dimmed when
// paused). A click starts, pauses or resumes the timer
// (TimerService.toggleTimer); a right click asks for its panel (openPanel).
// Used by the timer widget and, without the icon, by the clock joined to the
// timer.
Item {
    id: root

    property bool vertical: false
    // false: only the time, and nothing while neither runs (joined to the clock).
    property bool icon: true
    signal openPanel

    readonly property string counting: TimerService.shownTime

    implicitWidth: grid.implicitWidth
    implicitHeight: grid.implicitHeight
    width: implicitWidth
    height: implicitHeight

    Accessible.role: Accessible.Button
    Accessible.name: root.counting === "" ? TranslationService.tr("settings.widget.timer")
        : TranslationService.tr("timer.left", { time: root.counting })
    Accessible.description: TranslationService.tr("timer.clickHint")
    Accessible.onPressAction: TimerService.toggleTimer()

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            visible: root.icon
            name: "timer"
            tone: TimerService.timerState === "finished" ? "warning" : TimerService.timerState === "running" ? "accent" : "normal"
            size: "md"
        }

        // The time on a pill tinted with the palette's accent (it follows
        // the wallpaper's Wallust colours); the text keeps its readable tone.
        Rectangle {
            id: pill

            readonly property bool paused: TimerService.timerState === "paused" || TimerService.stopwatchState === "paused" && !TimerService.timerActive

            visible: root.counting !== ""
            width: time.implicitWidth + 2 * ThemeService.spacingSm
            height: time.implicitHeight + ThemeService.spacingSm / 2
            radius: ThemeService.radiusPill
            color: Qt.alpha(ThemeService.accent, pill.paused ? 0.1 : 0.28)
            border.width: 1
            border.color: pill.paused ? ThemeService.border : ThemeService.accent

            TextLabel {
                id: time

                anchors.centerIn: parent
                mono: true
                tone: pill.paused ? "muted" : "normal"
                horizontalAlignment: Text.AlignHCenter
                text: root.vertical ? root.counting.split(":").join("\n") : root.counting
            }
        }
    }

    // Over the whole badge; it takes the click from the bar's own handler.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.openPanel();
            else
                TimerService.toggleTimer();
        }
    }
}
