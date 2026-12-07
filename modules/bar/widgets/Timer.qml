pragma ComponentBehavior: Bound

import QtQuick
import qs.services.panels

// Timer and stopwatch in a bar of their own (P5-022, user request
// 2026-12-07): TimerBadge, the icon and, while the timer or the stopwatch
// runs or is paused, its time (the timer's first). Hovering opens the timer
// card; a click starts or pauses the timer (from timer.defaultMinutes), a
// right click pins the card. The clock can show the same joined to the hour
// (setting timer.withClock).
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

    // Clicks are the badge's: a click starts or pauses the timer, a right
    // click pins the panel.
    readonly property bool panelOnClick: false
    property string widgetId: ""

    width: badge.width
    height: badge.height

    TimerBadge {
        id: badge

        vertical: root.vertical
        onOpenPanel: PanelService.toggle(root.widgetId, root.screenScope?.name ?? "")
    }
}
