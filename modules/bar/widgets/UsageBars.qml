pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.applications
import qs.services.theme
import qs.services.usage

// Applications by time in use (P5-020, digital wellbeing): one row each with
// its name, its time and a bar as long as its share of the first. Shared by
// the wellbeing panel and the dashboard tile.
//
// Properties: rows ([{ id, count }] from UsageService.top("time", ...)),
// rowHeight.
Column {
    id: root

    property var rows: []
    property real rowHeight: Math.round(ThemeService.textSize * 1.9)
    readonly property int most: root.rows.length > 0 ? root.rows[0].count : 1

    spacing: Math.round(ThemeService.spacingSm / 2)

    Repeater {
        model: root.rows

        Item {
            id: row

            required property var modelData

            width: root.width
            height: root.rowHeight

            Accessible.role: Accessible.StaticText
            Accessible.name: `${name.text}: ${time.text}`

            Rectangle {
                width: Math.max(ThemeService.radius, Math.round(row.width * row.modelData.count / root.most))
                height: row.height
                radius: ThemeService.radius
                color: ThemeService.primary
                opacity: 0.18
            }

            TextLabel {
                id: name

                x: ThemeService.spacingSm
                width: row.width - time.width - 3 * ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                text: ApplicationService.applicationName(row.modelData.id) || row.modelData.id
            }

            TextLabel {
                id: time

                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                mono: true
                font.weight: Font.DemiBold
                text: UsageService.durationText(row.modelData.count, false)
            }
        }
    }
}
