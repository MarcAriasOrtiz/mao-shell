pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.bluetooth
import qs.services.config
import qs.services.panels
import qs.services.theme
import "../bar/widgets/bluetoothWidgetLogic.js" as Bt
import "../control-center/controlLogic.js" as Control

// Dashboard tile (P5-024): Bluetooth's switch and its devices.
//   1×1  the switch and how many devices are connected;
//   2×1  the switch and the first device, with connect or disconnect;
//   2×2  up to six devices with their battery.
// Option `show`: the connected devices only, or every paired one. A click on
// the header opens the Bluetooth dashboard (pairing lives there).
DashboardBlock {
    id: root

    readonly property var adapter: BluetoothService.adapter
    readonly property bool on: root.adapter?.enabled ?? false
    readonly property var shown: BluetoothService.devices.filter(d => root.options.show === "paired" || d.connected)
    readonly property int connected: BluetoothService.devices.filter(d => d.connected).length
    // A device row is as tall as its button (ActionButton's height).
    readonly property real deviceRow: Math.max(ThemeService.textSize * 1.3 + 2 * ThemeService.spacingSm, ThemeService.barThickness - 2 * ThemeService.spacingSm)

    centerContent: true

    icon: root.on ? "bluetooth" : "bluetooth-off"
    title: TranslationService.tr("bluetooth.title")
    note: root.narrow ? "" : Control.backend("bluetooth", BluetoothService.status === "ready")
    onClicked: PanelService.openSubpanel("bluetooth")

    Column {
        width: parent.width
        spacing: ThemeService.spacingSm

        TextLabel {
            visible: !BluetoothService.available
            width: parent.width
            wrapMode: Text.Wrap
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("bluetooth.unavailable")
        }

        Item {
            visible: BluetoothService.available
            width: parent.width
            height: power.height

            TextLabel {
                anchors.left: parent.left
                anchors.right: power.left
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                size: root.narrow ? "sm" : "normal"
                text: !root.on ? TranslationService.tr("bluetooth.off")
                    : root.narrow ? `${root.connected}` : TranslationService.tr("dashboard.bluetooth.connected", { n: root.connected })
            }

            Toggle {
                id: power

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: root.on
                busy: ["enable", "disable"].includes(BluetoothService.request?.action ?? "")
                enabled: root.adapter !== null && root.adapter.state !== "blocked"
                label: TranslationService.tr("bluetooth.title")
                onRequested: value => BluetoothService.setEnabled(value)
            }
        }

        Repeater {
            // As many as fit below the switch row.
            model: root.on && !root.narrow ? root.shown.slice(0, Math.max(1, root.rowsThatFit(root.deviceRow, ThemeService.spacingSm, power.height + ThemeService.spacingSm))) : []

            Item {
                id: device

                required property var modelData
                readonly property bool busy: BluetoothService.request?.address === device.modelData.address

                width: parent.width
                height: action.height

                Icon {
                    id: typeIcon

                    anchors.verticalCenter: parent.verticalCenter
                    name: Bt.deviceIcon(device.modelData.type)
                    size: "sm"
                    tone: device.modelData.connected ? "normal" : "muted"
                }

                TextLabel {
                    anchors.left: typeIcon.right
                    anchors.leftMargin: ThemeService.spacingSm
                    anchors.right: action.left
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: typeof device.modelData.battery === "number" && root.size === "large"
                        ? `${device.modelData.name} · ${device.modelData.battery} %` : device.modelData.name
                }

                ActionButton {
                    id: action

                    anchors.right: parent.right
                    busy: device.busy
                    text: TranslationService.tr(device.modelData.connected ? "bluetooth.disconnect" : "bluetooth.connect")
                    onClicked: device.modelData.connected ? BluetoothService.disconnectDevice(device.modelData.address)
                        : BluetoothService.connectDevice(device.modelData.address)
                }
            }
        }

        TextLabel {
            visible: root.on && !root.narrow && root.shown.length === 0
            width: parent.width
            elide: Text.ElideRight
            size: "sm"
            tone: "muted"
            text: TranslationService.tr(root.options.show === "paired" ? "bluetooth.none" : "dashboard.noDevices")
        }
    }
}
