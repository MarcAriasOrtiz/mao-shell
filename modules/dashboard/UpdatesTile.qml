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

    icon: Logic.icon(root.updateState)
    title: TranslationService.tr("settings.widget.updates")
    onClicked: PanelService.openSubpanel("updates")

    Column {
        width: parent.width
        spacing: ThemeService.spacingSm

        Row {
            spacing: ThemeService.spacingSm

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Math.round(ThemeService.textSizeXl * (root.narrow ? 1.4 : 1.8))
                mono: true
                text: `${UpdateService.count}`
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.narrow
                width: Math.max(0, root.width - 2 * ThemeService.spacingMd - x - check.width - ThemeService.spacingSm)
                elide: Text.ElideRight
                size: "sm"
                tone: "muted"
                text: TranslationService.tr(`updates.state.${root.updateState}`, { n: UpdateService.count })
            }

            IconButton {
                id: check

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
            model: root.size === "large" ? root.packages.slice(0, 4) : []

            TextLabel {
                required property var modelData

                width: parent.width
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
