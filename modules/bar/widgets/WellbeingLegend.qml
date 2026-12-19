pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.theme
import qs.services.usage
import "../../../services/usage/usageLogic.js" as Usage

// The legend of the wellbeing chart (P5-020): each part of the session with
// its colour, name, percentage and, unless `compact`, its time, so colour
// never carries identity alone.
//
// Properties: parts (usageLogic.sessionShares), compact, rowHeight.
Column {
    id: root

    property var parts: []
    property bool compact: false
    property real rowHeight: Math.round(ThemeService.textSize * 1.7)

    spacing: Math.round(ThemeService.spacingSm / 2)

    Repeater {
        model: root.parts

        Item {
            id: entry

            required property var modelData
            required property int index

            width: root.width
            height: root.rowHeight

            Accessible.role: Accessible.StaticText
            Accessible.name: `${name.text}: ${share.text}, ${UsageService.durationText(entry.modelData.seconds, false)}`

            Rectangle {
                id: swatch

                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 0.75)
                height: width
                radius: Math.round(width / 4)
                color: ThemeService[Usage.partColor(entry.modelData, entry.index)]
            }

            TextLabel {
                id: name

                x: swatch.width + ThemeService.spacingSm
                width: parent.width - x - share.width - (time.visible ? time.width : 0) - 2 * ThemeService.spacingMd
                anchors.verticalCenter: parent.verticalCenter
                size: root.compact ? "sm" : "normal"
                text: entry.modelData.kind === "app" ? (ApplicationService.applicationName(entry.modelData.id) || entry.modelData.id)
                    : TranslationService.tr(`wellbeing.part.${entry.modelData.kind}`)
            }

            TextLabel {
                id: share

                anchors.right: time.visible ? time.left : parent.right
                anchors.rightMargin: time.visible ? ThemeService.spacingMd : 0
                anchors.verticalCenter: parent.verticalCenter
                size: root.compact ? "sm" : "normal"
                mono: true
                font.weight: Font.DemiBold
                text: `${Math.round(entry.modelData.share * 100)} %`
            }

            TextLabel {
                id: time

                visible: !root.compact
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 5)
                horizontalAlignment: Text.AlignRight
                mono: true
                size: "sm"
                tone: "muted"
                text: UsageService.durationText(entry.modelData.seconds, true)
            }
        }
    }
}
