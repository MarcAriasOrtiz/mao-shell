pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.updates
import "../bar/widgets/updatesWidgetLogic.js" as Logic

// Dashboard tile (P5-024): pending package updates (UpdateService; nothing is
// checked because the tile shows).
//   1×1  the count;
//   2×1  the count, its state and "check now" (an icon);
//   2×2  also the first packages and "update in the terminal".
// A click on the header opens the updates dashboard.
DashboardBlock {
    id: root

    readonly property string updateState: Logic.state(UpdateService.status, UpdateService.checkFailed, UpdateService.count, UpdateService.lastCheck)
    readonly property var packages: Logic.merged(UpdateService.official, UpdateService.aur)
    readonly property real packageRow: Math.round(ThemeService.textSize * 1.4)

    centerContent: true

    icon: Logic.icon(root.updateState)
    title: TranslationService.tr("settings.widget.updates")
    onClicked: PanelService.openSubpanel("updates")

    Column {
        id: list

        width: parent.width
        spacing: ThemeService.spacingSm

        // The count, the state and the check button (the count alone and
        // centred one cell wide).
        Item {
            id: summary

            width: parent.width
            height: Math.max(count.height, check.visible ? check.height : 0)

            TextLabel {
                id: count

                anchors.verticalCenter: parent.verticalCenter
                x: root.narrow ? (parent.width - width) / 2 : 0
                font.pixelSize: Math.round(ThemeService.textSizeXl * (root.narrow ? 1.6 : 1.8))
                mono: true
                text: `${UpdateService.count}`
            }

            TextLabel {
                anchors.left: count.right
                anchors.leftMargin: ThemeService.spacingSm
                anchors.right: check.left
                anchors.rightMargin: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.narrow
                elide: Text.ElideRight
                size: "sm"
                tone: "muted"
                text: TranslationService.tr(`updates.state.${root.updateState}`, { n: UpdateService.count })
            }

            IconButton {
                id: check

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.narrow
                icon: "refresh"
                iconSize: "md"
                enabled: !UpdateService.checking
                label: TranslationService.tr("updates.check")
                onClicked: UpdateService.check()
            }
        }

        Repeater {
            // As many as fit between the count and the button.
            model: root.size === "large" ? root.packages.slice(0, root.rowsThatFit(root.packageRow, list.spacing,
                summary.height + list.spacing + (UpdateService.count > 0 ? openButton.height + list.spacing : 0))) : []

            TextLabel {
                required property var modelData

                width: parent.width
                height: root.packageRow
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                size: "sm"
                mono: true
                text: `${modelData.name}  ${modelData.to ?? ""}`
            }
        }

        Flow {
            visible: root.size === "large"
            width: parent.width
            spacing: ThemeService.spacingSm

            ActionButton {
                id: openButton

                visible: UpdateService.count > 0
                emphasized: true
                text: TranslationService.tr("updates.open")
                onClicked: {
                    UpdateService.openTerminal();
                    PanelService.close("dashboard");
                }
            }
        }
    }
}
