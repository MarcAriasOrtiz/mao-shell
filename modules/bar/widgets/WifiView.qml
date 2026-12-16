pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.inputs
import qs.components.layouts
import qs.components.text
import qs.services.config
import qs.services.network
import qs.services.panels
import qs.services.theme
import qs.services.focus

// Wi-Fi switch, networks, and one network's page: connect (with its password),
// disconnect and forget (COMPONENT_SPECS.md §14.4). It scans while it exists. The
// password lives only in its field, which is cleared when it is sent.
Column {
    id: root

    readonly property var wifi: NetworkService.wifi
    // The network whose page is open, "" for the list.
    property string chosen: ""

    spacing: ThemeService.spacing

    function choose(name: string) {
        NetworkService.clearFailure();
        // A password needs the keyboard, which only a pinned panel takes.
        if (PanelService.mode === "hover")
            PanelService.open(PanelService.activeName, PanelService.activeScreen, "pinned");
        root.chosen = name;
    }

    NetworkConsumer {
        scan: root.wifi?.enabled ?? false
    }

    Item {
        width: parent.width
        height: wifiSwitch.height

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: TranslationService.tr("network.wifi")
            font.bold: true
        }

        Toggle {
            id: wifiSwitch

            anchors.right: parent.right
            checked: root.wifi?.enabled ?? false
            busy: NetworkService.request?.action === "enable" || NetworkService.request?.action === "disable"
            enabled: root.wifi?.hardwareEnabled ?? false
            label: TranslationService.tr("network.wifi")
            onRequested: value => NetworkService.setWifiEnabled(value)
        }
    }

    TextLabel {
        visible: text !== ""
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: {
            if (NetworkService.failure !== null && NetworkService.failure.network === "")
                return TranslationService.tr(`network.error.${NetworkService.failure.reason}`);
            if (root.wifi !== null && !root.wifi.hardwareEnabled)
                return TranslationService.tr("network.wifi.blocked");
            return root.wifi !== null && !root.wifi.enabled ? TranslationService.tr("network.wifi.off") : "";
        }
    }

    Loader {
        width: parent.width
        active: root.wifi?.enabled ?? false
        visible: active
        sourceComponent: root.chosen === "" ? list : page
    }

    Component {
        id: list

        ScrollList {
            id: networks

            readonly property int rowHeight: Math.round(ThemeService.textSize * 3.4)

            implicitHeight: Math.max(1, Math.min(6, networks.count)) * networks.rowHeight
            label: TranslationService.tr("network.wifi")
            emptyText: TranslationService.tr("network.wifi.searching")
            // By index, so a signal change does not rebuild the rows.
            model: NetworkService.sortedWifi.length
            showCurrent: networks.activeFocus && FocusService.keyboard
            onActivated: index => root.choose(NetworkService.sortedWifi[index]?.name ?? "")

            delegate: Item {
                id: row

                required property int index
                readonly property var net: NetworkService.sortedWifi[row.index] ?? null
                readonly property string detail: {
                    if (row.net === null)
                        return "";
                    if (row.net.connected)
                        return "network.connected";
                    if (row.net.state === "connecting")
                        return "network.wifi.connecting";
                    if (row.net.known)
                        return "network.wifi.saved";
                    return { open: "network.wifi.open", password: "network.wifi.secured" }[row.net.security] ?? "network.wifi.unsupportedShort";
                }

                width: ListView.view?.width ?? 0
                height: networks.rowHeight

                Accessible.role: Accessible.ListItem
                Accessible.name: row.net?.name ?? ""
                Accessible.onPressAction: root.choose(row.net?.name ?? "")

                Rectangle {
                    anchors.fill: parent
                    radius: ThemeService.radiusSm
                    color: ThemeService.surfaceHovered
                    visible: rowPointer.containsMouse
                }

                Icon {
                    id: rowIcon

                    anchors.left: parent.left
                    anchors.leftMargin: ThemeService.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    name: row.net?.connected ? "check" : row.net?.security === "open" ? "wifi" : "lock"
                }

                Column {
                    anchors.left: rowIcon.right
                    anchors.leftMargin: ThemeService.spacing
                    anchors.right: signal.left
                    anchors.rightMargin: ThemeService.spacing
                    anchors.verticalCenter: parent.verticalCenter

                    TextLabel {
                        width: parent.width
                        text: row.net === null ? "" : NetworkService.displayName(`wifi:${row.net.name}`, row.net.name)
                        font.bold: row.net?.connected ?? false
                    }

                    TextLabel {
                        width: parent.width
                        text: row.detail === "" ? "" : TranslationService.tr(row.detail)
                        size: "sm"
                        tone: "muted"
                    }
                }

                TextLabel {
                    id: signal

                    anchors.right: parent.right
                    anchors.rightMargin: ThemeService.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    text: typeof row.net?.signal === "number" ? `${row.net.signal} %` : ""
                    size: "sm"
                    tone: "muted"
                    mono: true
                }

                MouseArea {
                    id: rowPointer

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.choose(row.net?.name ?? "")
                }
            }
        }
    }

    Component {
        id: page

        Column {
            id: details

            readonly property var net: NetworkService.wifiNetworks.find(n => n.name === root.chosen) ?? null
            readonly property string failed: NetworkService.failure?.network === root.chosen ? NetworkService.failure.reason : ""
            readonly property bool busy: NetworkService.request?.network === root.chosen
            readonly property bool known: details.net?.known ?? false
            readonly property bool connected: details.net?.connected ?? false
            // A saved network that failed may have a wrong password.
            readonly property bool asksPassword: details.net?.security === "password" && !details.connected && (!details.known || details.failed !== "")
            readonly property bool unsupported: details.net?.security === "unsupported" && !details.known
            property bool invalid: false
            property bool confirmForget: false

            width: parent?.width ?? 0
            spacing: ThemeService.spacing

            function connect() {
                // Without a new password, a saved network uses its own.
                const result = NetworkService.connectWifi(root.chosen, details.asksPassword ? password.text : "");
                details.invalid = result === "invalid password";
                if (result === "")
                    password.clear();
            }

            Row {
                spacing: ThemeService.spacing

                IconButton {
                    id: backButton

                    icon: "back"
                    label: TranslationService.tr("network.wifi.back")
                    onClicked: root.chosen = ""
                }

                ConnectionName {
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.width - backButton.width - ThemeService.spacing
                    nameFirst: true
                    aliasId: `wifi:${root.chosen}`
                    original: root.chosen
                    // The real name stays visible next to an alias.
                    label: NetworkService.displayName(aliasId, root.chosen) === root.chosen ? "" : root.chosen
                }
            }

            TextLabel {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                tone: "muted"
                text: {
                    if (details.net === null)
                        return TranslationService.tr("network.wifi.gone");
                    if (details.confirmForget)
                        return TranslationService.tr("network.wifi.forgetQuestion");
                    if (details.unsupported)
                        return TranslationService.tr("network.wifi.unsupported");
                    if (details.connected)
                        return TranslationService.tr("network.connected");
                    return details.net.state === "connecting" || details.busy && NetworkService.request.action === "connect" ? TranslationService.tr("network.wifi.connecting") : "";
                }
            }

            TextField {
                id: password

                visible: details.asksPassword && !details.confirmForget
                width: parent.width
                secret: true
                icon: "lock"
                placeholder: TranslationService.tr("network.wifi.password")
                maximumLength: 64
                enabled: !details.busy
                onAccepted: details.connect()
                onEdited: details.invalid = false

                function take() {
                    if (password.visible)
                        password.forceActiveFocus();
                }

                // Later: the panel takes the focus first when it is pinned.
                onVisibleChanged: Qt.callLater(password.take)
                Component.onCompleted: Qt.callLater(password.take)
            }

            Row {
                visible: details.invalid || details.failed !== ""
                spacing: ThemeService.spacingSm

                Icon {
                    name: "error"
                    tone: "error"
                }

                TextLabel {
                    width: Math.min(implicitWidth, root.width - ThemeService.textSizeXl - ThemeService.spacing)
                    wrapMode: Text.Wrap
                    text: TranslationService.tr(`network.error.${details.invalid ? "invalid" : details.failed || "failed"}`)
                }
            }

            Row {
                visible: !details.confirmForget
                spacing: ThemeService.spacing

                ActionButton {
                    visible: !details.connected && !details.unsupported
                    enabled: details.net !== null
                    emphasized: true
                    busy: details.busy && NetworkService.request.action === "connect"
                    text: TranslationService.tr("network.wifi.connect")
                    onClicked: details.connect()
                }

                ActionButton {
                    visible: details.connected
                    busy: details.busy && NetworkService.request.action === "disconnect"
                    text: TranslationService.tr("network.wifi.disconnect")
                    onClicked: NetworkService.disconnectWifi(root.chosen)
                }

                ActionButton {
                    visible: details.known
                    busy: details.busy && NetworkService.request.action === "forget"
                    text: TranslationService.tr("network.wifi.forget")
                    onClicked: details.confirmForget = true
                }
            }

            Row {
                visible: details.confirmForget
                spacing: ThemeService.spacing

                ActionButton {
                    text: TranslationService.tr("network.wifi.cancel")
                    onClicked: details.confirmForget = false
                }

                ActionButton {
                    destructive: true
                    text: TranslationService.tr("network.wifi.forget")
                    onClicked: {
                        details.confirmForget = false;
                        NetworkService.forgetWifi(root.chosen);
                    }
                }
            }
        }
    }
}
