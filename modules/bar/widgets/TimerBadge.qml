pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.timer

// The timer in a bar (P5-022): its icon and, while the timer or the stopwatch
// runs or is paused, its time. A click starts, pauses or resumes the timer
// (TimerService.toggleTimer); a right click asks for its panel (openPanel).
// Used by the timer widget and by the clock joined to the timer.
Item {
    id: root

    property bool vertical: false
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
            name: "timer"
            tone: TimerService.timerState === "finished" ? "warning" : TimerService.timerState === "running" ? "accent" : "normal"
            size: "md"
        }

        TextLabel {
            visible: root.counting !== ""
            mono: true
            tone: TimerService.timerState === "paused" || TimerService.stopwatchState === "paused" && !TimerService.timerActive ? "muted" : "normal"
            text: root.vertical ? root.counting.split(":").join("\n") : root.counting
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
