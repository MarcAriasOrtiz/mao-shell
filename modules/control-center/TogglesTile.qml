import QtQuick
import "../dashboard"

// Dashboard tile (P5-026): the quick toggles of the Control Center
// (QuickToggles), filling the tile.
DashboardBlock {
    id: root

    clickable: false
    showHeader: false

    QuickToggles {
        y: Math.max(0, (root.areaHeight - height) / 2)
        width: root.areaWidth
        room: root.areaHeight
    }
}
