pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.timer

// Timer and stopwatch in a bar of their own (P5-022, user request
// 2026-12-07): an icon and, while the timer or the stopwatch runs or is
// paused, its time (the timer's first). Hovering opens the timer card; a
// click pins it. The clock can show the same in its panel (its `timer`
// setting).
//
// Settings: none.
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        TimerCard {}
    }

    readonly property string counting: TimerService.shownTime

    width: grid.implicitWidth
    height: grid.implicitHeight

    Accessible.role: Accessible.Button
    Accessible.name: root.counting === "" ? TranslationService.tr("settings.widget.timer")
        : TranslationService.tr("timer.left", { time: root.counting })

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            name: "timer"
            tone: TimerService.timerState === "finished" ? "warning" : "normal"
            size: "md"
        }

        TextLabel {
            visible: root.counting !== ""
            mono: true
            tone: TimerService.timerState === "paused" || TimerService.stopwatchState === "paused" && !TimerService.timerActive ? "muted" : "normal"
            text: root.vertical ? root.counting.split(":").join("\n") : root.counting
        }
    }
}
