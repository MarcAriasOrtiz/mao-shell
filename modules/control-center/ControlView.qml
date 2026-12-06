pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.indicators
import qs.components.text
import "../dashboard"
import qs.services.applications
import qs.services.audio
import qs.services.bluetooth
import qs.services.config
import qs.services.network
import qs.services.panels
import qs.services.system
import qs.services.theme
import "controlLogic.js" as Logic
import "../bar/widgets/audioWidgetLogic.js" as Audio
import "../bar/widgets/networkWidgetLogic.js" as NetworkText
import "../../services/system/powerLogic.js" as Power

// The Control Center (COMPONENT_SPECS.md §21.5–21.8): the second view of the
// General Dashboard's panel. Network, audio, Bluetooth, display and system
// blocks; a click on a block's free space opens its detail as a subpanel,
// while its own controls act in place. Brightness and battery appear only
// when the hardware has them; the settings applications are the installed
// ones. Everything comes from the services.
Flickable {
    id: root

    readonly property real half: (root.width - ThemeService.spacingLg) / 2
    readonly property var ethernet: Logic.ethernet(NetworkService.devices)
    readonly property var connected: BluetoothService.devices.filter(x => x.connected)
    readonly property var battery: PowerService.battery
    readonly property var settingsApps: ApplicationService.settingsApps

    contentWidth: root.width
    contentHeight: column.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // Brightness is followed only while this view is shown.
    QtObject {
        id: brightnessConsumer

        property string key: ""
        readonly property bool active: root.visible

        function update() {
            if (brightnessConsumer.key === "")
                return;
            if (brightnessConsumer.active)
                BrightnessService.acquire(brightnessConsumer.key);
            else
                BrightnessService.release(brightnessConsumer.key);
        }

        onActiveChanged: brightnessConsumer.update()
        Component.onCompleted: {
            brightnessConsumer.key = BrightnessService.newKey();
            brightnessConsumer.update();
        }
        Component.onDestruction: BrightnessService.release(brightnessConsumer.key)
    }

    // A level: a button for the icon (mute), a slider and the percentage.
    component Level: Item {
        id: level

        property string icon: ""
        property string buttonLabel: ""
        property string label: ""
        property real value: 0
        property bool muted: false
        property bool buttonEnabled: true

        signal toggled()
        signal requested(real value)

        width: parent?.width ?? 0
        height: Math.max(button.height, slider.height)

        IconButton {
            id: button

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            icon: level.icon
            iconSize: "normal"
            label: level.buttonLabel
            enabled: level.buttonEnabled
            onClicked: level.toggled()
        }

        Slider {
            id: slider

            anchors.left: button.right
            anchors.leftMargin: ThemeService.spacingSm
            anchors.right: amount.left
            anchors.rightMargin: ThemeService.spacingSm
            anchors.verticalCenter: parent.verticalCenter
            enabled: level.enabled
            label: level.label
            value: level.value
            onRequested: value => level.requested(value)
        }

        TextLabel {
            id: amount

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: widest.advanceWidth
            horizontalAlignment: Text.AlignRight
            size: "sm"
            mono: true
            tone: level.muted ? "muted" : "normal"
            text: `${Math.round(level.value * 100)} %`

            TextMetrics {
                id: widest

                font.family: ThemeService.fontMono
                font.pixelSize: ThemeService.textSizeSm
                text: "100 %"
            }
        }
    }

    // A row with a text and a switch on the right.
    component SwitchRow: Item {
        id: row

        property string text: ""
        property alias checked: toggle.checked
        property alias busy: toggle.busy
        property alias switchEnabled: toggle.enabled

        signal requested(bool value)

        width: parent?.width ?? 0
        height: toggle.height

        TextLabel {
            anchors.left: parent.left
            anchors.right: toggle.left
            anchors.rightMargin: ThemeService.spacingSm
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: row.text
        }

        Toggle {
            id: toggle

            anchors.right: parent.right
            label: row.text
            onRequested: value => row.requested(value)
        }
    }

    Column {
        id: column

        width: root.width
        spacing: ThemeService.spacingLg

        Item {
            width: parent.width
            height: Math.max(leftColumn.height, rightColumn.height)

            // Sound and screen on the left, connections on the right.
            Column {
                id: leftColumn

                anchors.left: parent.left
                width: root.width - root.half - ThemeService.spacingLg
                spacing: ThemeService.spacingMd

                DashboardBlock {
                    width: parent.width
                    height: implicitHeight
                    icon: Audio.outputIcon(AudioService.sink)
                    title: TranslationService.tr("control.audio")
                    onClicked: PanelService.openSubpanel("audio")

                    Column {
                        width: parent.width
                        spacing: ThemeService.spacingSm

                        TextLabel {
                            visible: !AudioService.available
                            width: parent.width
                            wrapMode: Text.Wrap
                            tone: "muted"
                            text: TranslationService.tr("audio.unavailable")
                        }

                        TextLabel {
                            visible: AudioService.sink !== null
                            width: parent.width
                            elide: Text.ElideRight
                            size: "sm"
                            tone: "muted"
                            text: AudioService.sink?.description ?? ""
                        }

                        Level {
                            visible: AudioService.sink !== null
                            enabled: Audio.known(AudioService.sink)
                            icon: Audio.outputIcon(AudioService.sink)
                            buttonLabel: TranslationService.tr(AudioService.sink?.muted ? "audio.unmute" : "audio.mute")
                            label: TranslationService.tr("audio.outputVolume")
                            value: AudioService.sink?.volume ?? 0
                            muted: AudioService.sink?.muted ?? false
                            onToggled: AudioService.toggleMute("sink")
                            onRequested: value => AudioService.setVolume("sink", value)
                        }

                        TextLabel {
                            visible: AudioService.source !== null
                            width: parent.width
                            elide: Text.ElideRight
                            size: "sm"
                            tone: "muted"
                            text: AudioService.source?.description ?? ""
                        }

                        Level {
                            visible: AudioService.source !== null
                            enabled: Audio.known(AudioService.source)
                            icon: Audio.inputIcon(AudioService.source)
                            buttonLabel: TranslationService.tr(AudioService.source?.muted ? "audio.unmuteInput" : "audio.muteInput")
                            label: TranslationService.tr("audio.inputVolume")
                            value: AudioService.source?.volume ?? 0
                            muted: AudioService.source?.muted ?? false
                            onToggled: AudioService.toggleMute("source")
                            onRequested: value => AudioService.setVolume("source", value)
                        }
                    }
                }

                // Only with a backlight the kernel exposes (§21.6).
                DashboardBlock {
                    width: parent.width
                    height: implicitHeight
                    visible: BrightnessService.available
                    clickable: false
                    icon: "brightness"
                    title: TranslationService.tr("control.display")

                    Column {
                        width: parent.width
                        spacing: ThemeService.spacingSm

                        Repeater {
                            model: BrightnessService.devices.length

                            Level {
                                id: backlight

                                required property int index
                                readonly property var device: BrightnessService.devices[backlight.index] ?? null

                                icon: "brightness"
                                buttonEnabled: false
                                label: TranslationService.tr("control.brightness")
                                value: backlight.device?.fraction ?? 0
                                onRequested: value => BrightnessService.set(backlight.device?.name ?? "", value)
                            }
                        }
                    }
                }
            }

            Column {
                id: rightColumn

                anchors.right: parent.right
                width: root.half
                spacing: ThemeService.spacingMd

                DashboardBlock {
                    width: parent.width
                    height: implicitHeight
                    icon: NetworkText.icon(NetworkService.primary, NetworkService.wifi)
                    title: TranslationService.tr("network.title")
                    onClicked: PanelService.openSubpanel("network")

                    Column {
                        width: parent.width
                        spacing: ThemeService.spacingSm

                        TextLabel {
                            width: parent.width
                            elide: Text.ElideRight
                            text: NetworkService.primary === null ? TranslationService.tr(NetworkText.stateKey(NetworkService.status, null, NetworkService.connectivity))
                                : NetworkService.displayName(NetworkService.primaryId, NetworkService.primary.name)
                        }

                        Repeater {
                            model: root.ethernet

                            Row {
                                id: wired

                                required property var modelData

                                spacing: ThemeService.spacingSm

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "ethernet"
                                    size: "sm"
                                    tone: wired.modelData.connected ? "normal" : "muted"
                                }

                                TextLabel {
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: "sm"
                                    tone: "muted"
                                    text: `${wired.modelData.name} · ${TranslationService.tr(wired.modelData.connected ? "control.connected" : "control.disconnected")}`
                                }
                            }
                        }

                        SwitchRow {
                            visible: NetworkService.wifi !== null
                            text: TranslationService.tr("network.wifi")
                            checked: NetworkService.wifi?.enabled ?? false
                            busy: NetworkService.request?.action === "enable" || NetworkService.request?.action === "disable"
                            switchEnabled: NetworkService.wifi?.hardwareEnabled ?? false
                            onRequested: value => NetworkService.setWifiEnabled(value)
                        }

                        Repeater {
                            model: NetworkService.vpns

                            Row {
                                id: vpn

                                required property var modelData

                                spacing: ThemeService.spacingSm

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "vpn"
                                    size: "sm"
                                    tone: vpn.modelData.connected ? "normal" : "muted"
                                }

                                TextLabel {
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: "sm"
                                    tone: "muted"
                                    text: `${vpn.modelData.name} · ${TranslationService.tr(vpn.modelData.connected ? "network.vpn.on" : "network.vpn.off")}`
                                }
                            }
                        }
                    }
                }

                DashboardBlock {
                    width: parent.width
                    height: implicitHeight
                    icon: BluetoothService.adapter?.enabled ? "bluetooth" : "bluetooth-off"
                    title: TranslationService.tr("bluetooth.title")
                    onClicked: PanelService.openSubpanel("bluetooth")

                    Column {
                        width: parent.width
                        spacing: ThemeService.spacingSm

                        TextLabel {
                            visible: !BluetoothService.available
                            width: parent.width
                            wrapMode: Text.Wrap
                            tone: "muted"
                            text: TranslationService.tr("bluetooth.unavailable")
                        }

                        SwitchRow {
                            visible: BluetoothService.adapter !== null
                            text: TranslationService.tr(BluetoothService.adapter?.enabled ? "bluetooth.on" : "bluetooth.off")
                            checked: BluetoothService.adapter?.enabled ?? false
                            busy: ["enable", "disable"].includes(BluetoothService.request?.action ?? "")
                            switchEnabled: BluetoothService.adapter !== null && BluetoothService.adapter.state !== "blocked"
                            onRequested: value => BluetoothService.setEnabled(value)
                        }

                        Repeater {
                            model: root.connected

                            TextLabel {
                                id: device

                                required property var modelData

                                width: parent.width
                                elide: Text.ElideRight
                                size: "sm"
                                text: typeof device.modelData.battery === "number" ? `${device.modelData.name} · ${device.modelData.battery} %` : device.modelData.name
                            }
                        }

                        TextLabel {
                            visible: BluetoothService.adapter?.enabled === true && root.connected.length === 0
                            width: parent.width
                            size: "sm"
                            tone: "muted"
                            text: TranslationService.tr("dashboard.noDevices")
                        }
                    }
                }
            }
        }

        // Battery (only with one, §21.7) and the system settings applications
        // (§21.8).
        DashboardBlock {
            width: parent.width
            height: implicitHeight
            clickable: false
            icon: "settings"
            title: TranslationService.tr("control.system")

            Column {
                width: parent.width
                spacing: ThemeService.spacingMd

                Row {
                    id: batteryRow

                    readonly property var detail: Logic.batteryDetail(root.battery,
                        Power.duration(root.battery?.state === "charging" ? root.battery?.timeToFull : root.battery?.timeToEmpty))

                    visible: root.battery !== null
                    width: parent.width
                    spacing: ThemeService.spacingMd

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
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
                                text: `${root.battery?.percent ?? 0} %`
                            }

                            TextLabel {
                                size: "sm"
                                tone: "muted"
                                text: TranslationService.tr(root.battery?.onBattery ? "control.battery.onBattery" : "control.battery.ac")
                            }
                        }

                        Meter {
                            width: Math.min(parent.width, 280)
                            value: (root.battery?.percent ?? 0) / 100
                        }

                        TextLabel {
                            visible: batteryRow.detail.key !== ""
                            size: "sm"
                            tone: "muted"
                            text: batteryRow.detail.key === "" ? "" : TranslationService.tr(batteryRow.detail.key, batteryRow.detail.args)
                        }
                    }
                }

                // mao-shell's own settings live in mao-shell (§21.8).
                ActionButton {
                    text: TranslationService.tr("control.maoSettings")
                    onClicked: {
                        SettingsService.openSection("", "");
                        PanelService.close("dashboard");
                    }
                }

                Column {
                    visible: root.settingsApps.length > 0
                    width: parent.width
                    spacing: ThemeService.spacingSm

                    TextLabel {
                        size: "sm"
                        tone: "muted"
                        text: TranslationService.tr("control.settingsApps")
                    }

                    Flow {
                        width: parent.width
                        spacing: ThemeService.spacingSm

                        Repeater {
                            model: root.settingsApps

                            SettingsApp {
                                required property var modelData

                                app: modelData
                            }
                        }
                    }
                }
            }
        }
    }
}
