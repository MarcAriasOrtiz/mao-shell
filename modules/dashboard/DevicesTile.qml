pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.audio
import qs.services.bluetooth
import qs.services.config
import qs.services.panels
import qs.services.theme
import "dashboardLogic.js" as Logic

// Dashboard tile (P5-024): the audio output in use and the connected
// Bluetooth devices (more of them when large). A click opens the Bluetooth
// dashboard as a subpanel.
DashboardBlock {
    id: root

    // As many devices as fit below the output.
    readonly property var devices: Logic.connectedDevices(BluetoothService.devices,
        Math.max(1, root.rowsThatFit(ThemeService.textSize * 1.5, 0, AudioService.sink !== null ? ThemeService.textSize * 1.8 : 0) - 1))

    icon: "bluetooth"
    title: TranslationService.tr("dashboard.devices")
    onClicked: PanelService.openSubpanel("bluetooth")

    centerContent: true

    Column {
        width: parent.width

        TextLabel {
            width: parent.width
            elide: Text.ElideRight
            visible: AudioService.sink !== null
            size: root.narrow ? "sm" : "lg"
            text: AudioService.sink?.description ?? ""
        }

        Repeater {
            model: root.devices.shown

            TextLabel {
                id: device

                required property var modelData

                width: parent.width
                height: Math.round(ThemeService.textSize * 1.5)
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                size: root.narrow ? "sm" : "normal"
                text: typeof device.modelData.battery === "number" ? `${device.modelData.name} · ${device.modelData.battery} %` : device.modelData.name
            }
        }

        TextLabel {
            width: parent.width
            elide: Text.ElideRight
            size: "sm"
            tone: "muted"
            visible: root.devices.more > 0 || root.devices.shown.length === 0
            text: root.devices.more > 0 ? TranslationService.tr("dashboard.moreDevices", { n: root.devices.more })
                : TranslationService.tr(BluetoothService.available ? "dashboard.noDevices" : "bluetooth.unavailable")
        }
    }
}
