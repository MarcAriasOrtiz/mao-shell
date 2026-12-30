pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.system
import qs.services.theme
import "../../services/system/cleanupLogic.js" as Logic

// Dashboard tile (P7-001): what can be freed on the disk, measured when it
// appears and at most every ten minutes. 1×1: the size; 2×1: also the disk;
// 2×2: also the largest categories. A click opens the cleanup.
DashboardBlock {
    id: root

    readonly property real rowHeight: Math.round(ThemeService.textSize * 1.5)

    icon: "drive"
    title: TranslationService.tr("dashboard.tile.cleanup")
    centerContent: true
    onClicked: PanelService.openSubpanel("cleanup")
    Component.onCompleted: CleanupService.refresh(600000)

    Column {
        id: list

        width: parent.width
        spacing: ThemeService.spacingSm

        TextLabel {
            id: number

            width: parent.width
            horizontalAlignment: root.narrow ? Text.AlignHCenter : Text.AlignLeft
            size: "xl"
            mono: true
            font.weight: Font.DemiBold
            text: CleanupService.status === "ready" ? CleanupService.formatSize(CleanupService.total) : "…"
        }

        TextLabel {
            id: caption

            visible: !root.narrow
            width: parent.width
            elide: Text.ElideRight
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("cleanup.canFree")
        }

        CleanupBar {
            id: bar

            visible: !root.narrow && CleanupService.disk !== null
            width: parent.width
        }

        Repeater {
            model: root.size === "large" ? CleanupService.items.slice(0, root.rowsThatFit(root.rowHeight, list.spacing,
                number.height + caption.height + bar.height + 3 * list.spacing)) : []

            Item {
                id: row

                required property var modelData

                width: list.width
                height: root.rowHeight

                Rectangle {
                    id: swatch

                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(ThemeService.textSize * 0.75)
                    height: width
                    radius: Math.round(width / 4)
                    color: ThemeService.categoryColors[Logic.COLOUR_ORDER.indexOf(row.modelData.id)] ?? ThemeService.primary
                }

                TextLabel {
                    anchors.left: swatch.right
                    anchors.leftMargin: ThemeService.spacing
                    anchors.right: amount.left
                    anchors.rightMargin: ThemeService.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    size: "sm"
                    text: CleanupService.nameOf(row.modelData.id)
                }

                TextLabel {
                    id: amount

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    size: "sm"
                    tone: "muted"
                    mono: true
                    text: CleanupService.formatSize(row.modelData.bytes)
                }
            }
        }
    }
}
