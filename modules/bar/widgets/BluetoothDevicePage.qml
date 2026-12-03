pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.bluetooth
import qs.services.config
import qs.services.theme
import "bluetoothWidgetLogic.js" as Logic

// One Bluetooth device (COMPONENT_SPECS.md §15.4, §15.5): details, connect, disconnect,
// remove, and pair with its questions. Leaving it cancels a pairing.
Column {
    id: root

    property string address: ""

    readonly property var device: BluetoothService.devices.find(d => d.address === root.address) ?? BluetoothService.nearby.find(d => d.address === root.address) ?? null
    readonly property bool paired: root.device?.paired ?? false
    readonly property bool connected: root.device?.connected ?? false
    readonly property var pairing: BluetoothService.pairing?.address === root.address ? BluetoothService.pairing : null
    readonly property var prompt: root.pairing?.prompt ?? null
    readonly property string kind: root.prompt?.kind ?? ""
    readonly property string action: BluetoothService.request?.address === root.address ? BluetoothService.request.action : ""
    readonly property bool typed: root.kind === "pin" || root.kind === "passkey"
    readonly property bool yesNo: ["confirm", "authorize", "service"].includes(root.kind)
    readonly property bool free: BluetoothService.request === null && BluetoothService.pairing === null
    property bool confirmRemove: false
    property bool invalid: false
    // A removed device has nothing left to show.
    property bool wasPaired: false

    signal closed
    signal pairedNow

    spacing: ThemeService.spacing

    function leave() {
        BluetoothService.cancelPairing();
        root.closed();
    }

    function answer(text: string) {
        root.invalid = !BluetoothService.answerPairing(text);
        if (!root.invalid)
            code.clear();
    }

    onPromptChanged: root.invalid = false
    onPairedChanged: {
        if (root.paired && !root.wasPaired)
            root.pairedNow();
        if (!root.paired && root.wasPaired)
            Qt.callLater(root.closed);
        root.wasPaired = root.paired;
    }
    Component.onCompleted: root.wasPaired = root.paired

    Row {
        spacing: ThemeService.spacing

        IconButton {
            id: backButton

            icon: "back"
            label: TranslationService.tr("bluetooth.back")
            onClicked: root.leave()
        }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: Logic.deviceIcon(root.device?.type ?? "")
        }

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, root.width - backButton.width - ThemeService.textSizeXl - 2 * ThemeService.spacing)
            text: root.device?.name ?? ""
            font.bold: true
        }
    }

    component Fact: Item {
        id: fact

        property string label: ""
        property string value: ""
        property bool mono: false

        visible: fact.value !== ""
        width: root.width
        height: factLabel.height

        TextLabel {
            id: factLabel

            text: fact.label
            tone: "muted"
        }

        TextLabel {
            anchors.left: factLabel.right
            anchors.leftMargin: ThemeService.spacing
            anchors.right: parent.right
            horizontalAlignment: Text.AlignRight
            mono: fact.mono
            text: fact.value
        }
    }

    Column {
        visible: root.device !== null && root.pairing === null && !root.confirmRemove
        spacing: ThemeService.spacingSm

        Fact {
            label: TranslationService.tr("bluetooth.type")
            value: root.device === null ? "" : TranslationService.tr(Logic.typeKey(root.device.type))
        }

        Fact {
            label: TranslationService.tr("bluetooth.state")
            value: TranslationService.tr(Logic.deviceKey(root.device))
        }

        Fact {
            label: TranslationService.tr("bluetooth.battery")
            value: typeof root.device?.battery === "number" ? `${root.device.battery} %` : ""
        }

        Fact {
            label: TranslationService.tr("bluetooth.address")
            value: root.device?.address ?? ""
            mono: true
        }
    }

    // What is asked, in words.
    TextLabel {
        visible: text !== ""
        width: root.width
        wrapMode: Text.Wrap
        text: {
            if (root.device === null)
                return TranslationService.tr("bluetooth.gone");
            if (root.confirmRemove)
                return TranslationService.tr("bluetooth.removeQuestion");
            if (root.pairing === null)
                return "";
            return TranslationService.tr(root.kind === "" ? (root.pairing.paired ? "bluetooth.device.connecting" : "bluetooth.pairing") : `bluetooth.prompt.${root.kind}`);
        }
    }

    TextLabel {
        visible: text !== ""
        text: root.prompt?.code ?? ""
        size: "xl"
        mono: true
        font.bold: true
    }

    TextField {
        id: code

        visible: root.typed
        width: root.width
        icon: "lock"
        placeholder: TranslationService.tr(root.kind === "pin" ? "bluetooth.pin" : "bluetooth.passkey")
        maximumLength: 16
        onAccepted: root.answer(code.text)
        onEdited: root.invalid = false

        function take() {
            if (code.visible)
                code.forceActiveFocus();
        }

        onVisibleChanged: Qt.callLater(code.take)
    }

    Row {
        visible: root.invalid || BluetoothService.failure?.address === root.address
        spacing: ThemeService.spacingSm

        Icon {
            name: "error"
            tone: "error"
        }

        TextLabel {
            width: Math.min(implicitWidth, root.width - ThemeService.textSizeXl - ThemeService.spacing)
            wrapMode: Text.Wrap
            text: TranslationService.tr(`bluetooth.error.${root.invalid ? "invalid" : BluetoothService.failure?.reason ?? "failed"}`)
        }
    }

    Row {
        visible: root.pairing === null && !root.confirmRemove
        spacing: ThemeService.spacing

        ActionButton {
            visible: root.device !== null && !root.paired && !root.connected
            enabled: root.free && BluetoothService.pairingAvailable
            emphasized: true
            text: TranslationService.tr("bluetooth.pair")
            onClicked: BluetoothService.pairDevice(root.address)
        }

        ActionButton {
            visible: root.paired && !root.connected
            enabled: root.free || root.action === "connect"
            emphasized: true
            busy: root.action === "connect"
            text: TranslationService.tr("bluetooth.connect")
            onClicked: BluetoothService.connectDevice(root.address)
        }

        ActionButton {
            visible: root.connected
            enabled: root.free || root.action === "disconnect"
            busy: root.action === "disconnect"
            text: TranslationService.tr("bluetooth.disconnect")
            onClicked: BluetoothService.disconnectDevice(root.address)
        }

        ActionButton {
            visible: root.paired
            enabled: root.free || root.action === "remove"
            busy: root.action === "remove"
            text: TranslationService.tr("bluetooth.remove")
            onClicked: root.confirmRemove = true
        }
    }

    Row {
        visible: root.confirmRemove
        spacing: ThemeService.spacing

        ActionButton {
            text: TranslationService.tr("bluetooth.cancel")
            onClicked: root.confirmRemove = false
        }

        ActionButton {
            destructive: true
            text: TranslationService.tr("bluetooth.remove")
            onClicked: {
                root.confirmRemove = false;
                BluetoothService.removeDevice(root.address);
            }
        }
    }

    Row {
        visible: root.pairing !== null
        spacing: ThemeService.spacing

        ActionButton {
            visible: root.yesNo || root.typed
            emphasized: true
            text: TranslationService.tr(root.kind === "confirm" ? "bluetooth.matches" : root.typed ? "bluetooth.send" : "bluetooth.allow")
            onClicked: root.answer(root.typed ? code.text : "yes")
        }

        ActionButton {
            visible: root.yesNo
            text: TranslationService.tr("bluetooth.reject")
            onClicked: root.answer("no")
        }

        ActionButton {
            visible: !root.yesNo
            text: TranslationService.tr("bluetooth.cancel")
            onClicked: BluetoothService.cancelPairing()
        }
    }
}
