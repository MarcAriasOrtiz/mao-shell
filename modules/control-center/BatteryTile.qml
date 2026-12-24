import QtQuick
import qs.components.icons
import qs.components.indicators
import qs.components.text
import "../dashboard"
import qs.services.config
import qs.services.system
import qs.services.theme
import "controlLogic.js" as Logic
import "../../services/system/powerLogic.js" as Power

// Dashboard tile (P5-026, COMPONENT_SPECS §21.7): the battery's charge, its
// source of power and the time left or to full. Shown only with a battery
// (GeneralView).
DashboardBlock {
    id: root

    readonly property var battery: PowerService.battery
    readonly property var detail: Logic.batteryDetail(root.battery,
        Power.duration(root.battery?.state === "charging" ? root.battery?.timeToFull : root.battery?.timeToEmpty))

    clickable: false
    showHeader: !root.narrow
    icon: Logic.batteryIcon(root.battery)
    title: TranslationService.tr("control.battery")
    centerContent: true

    Row {
        width: root.areaWidth
        spacing: ThemeService.spacingMd

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.narrow
            name: Logic.batteryIcon(root.battery)
            size: "lg"
            tone: PowerService.alertLevel === "critical" ? "error" : PowerService.alertLevel === "low" ? "warning" : "normal"
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x
            spacing: ThemeService.spacingSm

            Row {
                spacing: ThemeService.spacingSm

                TextLabel {
                    font.bold: true
                    mono: true
                    size: root.narrow ? "normal" : "lg"
                    text: `${root.battery?.percent ?? 0} %`
                }

                TextLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.narrow
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr(root.battery?.onBattery ? "control.battery.onBattery" : "control.battery.ac")
                }
            }

            Meter {
                width: parent.width
                value: (root.battery?.percent ?? 0) / 100
            }

            TextLabel {
                width: parent.width
                visible: root.detail.key !== ""
                elide: Text.ElideRight
                size: "sm"
                tone: "muted"
                text: root.detail.key === "" ? "" : TranslationService.tr(root.detail.key, root.detail.args)
            }
        }
    }
}
