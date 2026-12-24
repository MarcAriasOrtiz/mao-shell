pragma ComponentBehavior: Bound

import QtQuick
import qs.components.motion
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
// Properties: parts (usageLogic.sessionShares), compact, rowHeight, columns
// (the parts fill the rows first, side by side when there are two),
// highlighted (the entry shown lit, -1 for none; the owner sets it with the
// chart's hovered part); hoveredIndex (the entry under the pointer, -1).
Grid {
    id: root

    property var parts: []

    // A part's colour (usageLogic.partColor): its theme colour over the surface.
    function colorOf(part, index) {
        const c = Usage.partColor(part, index), s = ThemeService.surface;
        return Qt.tint(ThemeService[c.role], Qt.rgba(s.r, s.g, s.b, 1 - c.strength));
    }
    property bool compact: false
    property int highlighted: -1
    // Set by the entries.
    property int hoveredIndex: -1
    property real rowHeight: Math.round(ThemeService.textSize * 1.7)
    readonly property real entryWidth: Math.floor((root.width - (root.columns - 1) * root.columnSpacing) / Math.max(1, root.columns))

    columns: 1
    flow: Grid.TopToBottom
    rows: Math.max(1, Math.ceil(root.parts.length / Math.max(1, root.columns)))
    rowSpacing: Math.round(ThemeService.spacingSm / 2)
    columnSpacing: ThemeService.spacingLg

    Repeater {
        model: root.parts

        Item {
            id: entry

            required property var modelData
            required property int index

            readonly property bool lit: root.highlighted === entry.index

            width: root.entryWidth
            height: root.rowHeight
            opacity: root.highlighted >= 0 && !entry.lit ? 0.55 : 1

            Behavior on opacity {
                FadeAnimation {}
            }

            HoverHandler {
                onHoveredChanged: {
                    if (hovered)
                        root.hoveredIndex = entry.index;
                    else if (root.hoveredIndex === entry.index)
                        root.hoveredIndex = -1;
                }
            }

            Component.onDestruction: {
                if (root.hoveredIndex === entry.index)
                    root.hoveredIndex = -1;
            }

            // Lit: a soft backdrop.
            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: -ThemeService.spacingSm / 2
                anchors.rightMargin: -ThemeService.spacingSm / 2
                radius: ThemeService.radiusSm
                color: ThemeService.surfaceHovered
                opacity: entry.lit ? 1 : 0
                visible: opacity > 0

                Behavior on opacity {
                    FadeAnimation {}
                }
            }

            Accessible.role: Accessible.StaticText
            Accessible.name: `${name.text}: ${share.text}, ${UsageService.durationText(entry.modelData.seconds, false)}`

            Rectangle {
                id: swatch

                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 0.75)
                height: width
                radius: Math.round(width / 4)
                color: root.colorOf(entry.modelData, entry.index)
                scale: entry.lit ? 1.3 : 1

                Behavior on scale {
                    MoveAnimation {
                        speed: "fast"
                    }
                }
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
