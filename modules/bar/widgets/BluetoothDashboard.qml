pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.text
import qs.services.bluetooth
import qs.services.config
import qs.services.panels
import qs.services.theme
import "../../../services/bluetooth/bluetoothLogic.js" as Devices
import "bluetoothWidgetLogic.js" as Logic

// Bluetooth dashboard (COMPONENT_SPECS.md §15.3, §15.4): switch, devices by category,
// a search for new ones, and one device's page. It discovers only while the search
// is shown, and a pairing is cancelled when it closes.
Column {
    id: root

    readonly property int contentWidth: Math.round(360 * ThemeService.uiScale)
    readonly property var adapter: BluetoothService.adapter
    readonly property bool on: root.adapter?.enabled ?? false
    property bool searching: false
    // The device whose page is open, "" for the list.
    property string chosen: ""

    width: root.contentWidth
    spacing: ThemeService.spacing

    // A panel opened by hovering would close under a search or a code.
    function pin() {
        if (PanelService.mode === "hover")
            PanelService.open(PanelService.activeName, PanelService.activeScreen, "pinned");
    }

    function choose(address: string) {
        if (address === "")
            return;
        BluetoothService.clearFailure();
        root.pin();
        root.chosen = address;
    }

    onOnChanged: {
        if (!root.on) {
            root.searching = false;
            root.chosen = "";
        }
    }
    Component.onDestruction: BluetoothService.cancelPairing()

    BluetoothConsumer {
        // Not while pairing or connecting: discovery slows them down.
        scan: root.searching && BluetoothService.pairing === null && BluetoothService.request === null
    }

    Item {
        width: parent.width
        height: Math.max(title.height, powerSwitch.height)

        TextLabel {
            id: title

            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: powerSwitch.left
            anchors.rightMargin: ThemeService.spacing
            wrapMode: Text.Wrap
            size: "lg"
            text: TranslationService.tr(Logic.stateKey(BluetoothService.status, root.adapter, BluetoothService.connectedCount))
        }

        Toggle {
            id: powerSwitch

            visible: root.adapter !== null
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            checked: root.on
            busy: ["enable", "disable"].includes(BluetoothService.request?.action ?? "")
            enabled: root.adapter?.state !== "blocked"
            label: TranslationService.tr("bluetooth.title")
            onRequested: value => BluetoothService.setEnabled(value)
        }
    }

    TextLabel {
        visible: BluetoothService.failure !== null && BluetoothService.failure.address === ""
        width: parent.width
        wrapMode: Text.Wrap
        text: BluetoothService.failure === null ? "" : TranslationService.tr("bluetooth.error.failed")
    }

    Loader {
        width: parent.width
        active: root.on
        visible: active
        sourceComponent: root.chosen !== "" ? page : root.searching ? search : list
    }

    Component {
        id: list

        Column {
            spacing: ThemeService.spacing
            width: parent?.width ?? 0

            BluetoothDeviceList {
                width: parent.width
                rows: Logic.rows(BluetoothService.devices, Devices.byCategory)
                label: TranslationService.tr("bluetooth.devices")
                emptyText: TranslationService.tr("bluetooth.none")
                onChosen: address => root.choose(address)
            }

            ActionButton {
                visible: BluetoothService.pairingAvailable
                text: TranslationService.tr("bluetooth.search")
                onClicked: {
                    root.pin();
                    root.searching = true;
                }
            }

            TextLabel {
                visible: !BluetoothService.pairingAvailable
                width: parent.width
                wrapMode: Text.Wrap
                tone: "muted"
                text: TranslationService.tr("bluetooth.noAgent")
            }
        }
    }

    Component {
        id: search

        Column {
            spacing: ThemeService.spacing
            width: parent?.width ?? 0

            Row {
                spacing: ThemeService.spacing

                IconButton {
                    id: back

                    icon: "back"
                    label: TranslationService.tr("bluetooth.back")
                    onClicked: root.searching = false
                }

                TextLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    text: TranslationService.tr("bluetooth.searchTitle")
                    font.bold: true
                }
            }

            TextLabel {
                width: parent.width
                wrapMode: Text.Wrap
                tone: "muted"
                size: "sm"
                text: TranslationService.tr("bluetooth.searchHint")
            }

            BluetoothDeviceList {
                width: parent.width
                rows: Logic.rows(BluetoothService.nearby, Devices.byCategory)
                label: TranslationService.tr("bluetooth.searchTitle")
                emptyText: TranslationService.tr("bluetooth.searching")
                onChosen: address => root.choose(address)
            }
        }
    }

    Component {
        id: page

        BluetoothDevicePage {
            width: parent?.width ?? 0
            address: root.chosen
            onClosed: root.chosen = ""
            onPairedNow: root.searching = false
        }
    }
}
