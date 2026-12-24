pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.text
import qs.services.audio
import qs.services.config
import qs.services.panels
import qs.services.theme
import "../bar/widgets/audioWidgetLogic.js" as Audio
import "../control-center"
import "../control-center/controlLogic.js" as Control

// Dashboard tile (P5-024): the sound, shown as its `view` option says:
//   dial     the volume wheel with the sound ring inside (and, when there is
//            room beside it, the output's name and the microphone);
//   sliders  output and microphone sliders with their mute buttons (and,
//            from two rows, the devices, a click unfolds them to choose);
//   wave     the sound wave filling the tile, the volume over it;
//   bars     the same as bars;
//   ring     the sound ring alone, the volume in the middle.
// The wheel over the tile changes the output volume. The sound data comes
// from VisualizerService (one cava for everything), only while a view that
// draws it is shown. A click on the header opens the audio dashboard.
DashboardBlock {
    id: root

    readonly property string view: root.options.view ?? "dial"
    readonly property bool drawsSound: root.view !== "sliders"
    readonly property var sink: AudioService.sink
    readonly property var source: AudioService.source
    readonly property var values: VisualizerService.values

    function four(k: int): vector4d {
        const v = root.values;
        return Qt.vector4d(v[k] ?? 0, v[k + 1] ?? 0, v[k + 2] ?? 0, v[k + 3] ?? 0);
    }

    function changeVolume(step: real) {
        if (Audio.known(root.sink))
            AudioService.setVolume("sink", Math.max(0, Math.min(1, (root.sink.volume ?? 0) + step)));
    }

    icon: Audio.outputIcon(root.sink)
    title: TranslationService.tr("control.audio")
    note: root.narrow ? "" : Control.backend("audio", AudioService.status === "ready")
    showHeader: root.view === "sliders"
    onClicked: PanelService.openSubpanel("audio")

    VisualizerConsumer {
        active: root.visible && root.drawsSound
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.changeVolume(event.angleDelta.y > 0 ? 0.05 : -0.05)
    }

    TextLabel {
        visible: root.sink === null
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: TranslationService.tr(AudioService.available ? "audio.noOutput" : "audio.unavailable")
    }

    // The area the views draw in.
    Item {
        id: area

        visible: root.sink !== null
        width: parent.width
        height: parent.height

        // dial ------------------------------------------------------------
        Item {
            id: dialView

            readonly property real side: Math.min(area.height, root.narrow ? area.width : Math.min(area.width, Math.round(168 * ThemeService.uiScale)))

            visible: root.view === "dial"
            anchors.fill: parent

            ShaderEffect {
                readonly property color accentColor: ThemeService.accent

                visible: VisualizerService.running
                anchors.centerIn: dial
                width: 2 * (dial.arcRadius - dial.thickness / 2 - 3)
                height: width
                property size size: Qt.size(width, height)
                property real base: width * 0.3
                property real amp: width / 2 - 1.5 - base
                property vector4d color: Qt.vector4d(accentColor.r, accentColor.g, accentColor.b, 1)
                property vector4d v0: root.four(0)
                property vector4d v1: root.four(4)
                property vector4d v2: root.four(8)
                property vector4d v3: root.four(12)
                property vector4d v4: root.four(16)
                property vector4d v5: root.four(20)
                fragmentShader: `file://${Quickshell.shellPath("assets/shaders/ring.frag.qsb")}`
            }

            Dial {
                id: dial

                x: root.narrow || side.visible ? 0 : (area.width - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                width: dialView.side
                height: dialView.side
                enabled: Audio.known(root.sink)
                label: TranslationService.tr("audio.outputVolume")
                value: root.sink?.volume ?? 0
                onRequested: value => AudioService.setVolume("sink", value)

                IconButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: dial.width >= 96 * ThemeService.uiScale
                    icon: Audio.outputIcon(root.sink)
                    iconSize: "md"
                    label: TranslationService.tr(root.sink?.muted ? "audio.unmute" : "audio.mute")
                    onClicked: AudioService.toggleMute("sink")
                }
            }

            // Beside the dial when the tile is wide enough.
            Column {
                id: side

                visible: !root.narrow && area.width - dialView.side > 160 * ThemeService.uiScale
                anchors.left: dial.right
                anchors.leftMargin: ThemeService.spacingLg
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: ThemeService.spacingSm

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.sink?.description ?? ""
                }

                TextLabel {
                    visible: root.sink?.muted ?? false
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr("audio.muted")
                }

                SoundRow {
                    width: parent.width
                    kind: "source"
                }
            }
        }

        // sliders (with the devices when tall enough, to choose another) ----------------
        // Output and microphone each centred in half of the tile, so they
        // spread over its height.
        Column {
            visible: root.view === "sliders"
            width: parent.width
            height: parent.height

            Item {
                width: parent.width
                height: parent.height / 2

                Column {
                    width: parent.width
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: ThemeService.spacingSm

                    DevicePicker {
                        visible: root.cells.height >= 2
                        width: parent.width
                        kind: "sink"
                        devices: AudioService.sinks
                        current: root.sink
                    }

                    SoundRow {
                        width: parent.width
                        kind: "sink"
                    }
                }
            }

            Item {
                width: parent.width
                height: parent.height / 2

                Column {
                    width: parent.width
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: ThemeService.spacingSm

                    DevicePicker {
                        visible: root.cells.height >= 2 && root.source !== null
                        width: parent.width
                        kind: "source"
                        devices: AudioService.sources
                        current: root.source
                    }

                    SoundRow {
                        width: parent.width
                        kind: "source"
                    }
                }
            }
        }

        // wave ------------------------------------------------------------
        ShaderEffect {
            readonly property color accentColor: ThemeService.accent

            visible: root.view === "wave"
            anchors.fill: parent
            property size size: Qt.size(width, height)
            property real base: 2
            property real amp: height * 0.8
            property vector4d color: Qt.vector4d(accentColor.r, accentColor.g, accentColor.b, 1)
            property vector4d v0: root.four(0)
            property vector4d v1: root.four(4)
            property vector4d v2: root.four(8)
            property vector4d v3: root.four(12)
            property vector4d v4: root.four(16)
            property vector4d v5: root.four(20)
            fragmentShader: `file://${Quickshell.shellPath("assets/shaders/tilewave.frag.qsb")}`
        }

        // bars: the lowest frequencies in the middle, mirrored.
        Row {
            id: bars

            readonly property int count: 24
            readonly property real barWidth: Math.max(2, (area.width - (bars.count - 1) * bars.spacing) / bars.count)

            visible: root.view === "bars"
            anchors.bottom: parent.bottom
            spacing: 3

            Repeater {
                model: bars.count

                Rectangle {
                    required property int index
                    readonly property int band: Math.abs(index - (bars.count - 1) / 2) * 2

                    anchors.bottom: parent.bottom
                    width: bars.barWidth
                    height: 3 + (area.height * 0.8) * (root.values[Math.floor(band)] ?? 0)
                    radius: Math.min(width / 2, 3)
                    color: ThemeService.accent
                    opacity: 0.85
                }
            }
        }

        // ring ------------------------------------------------------------
        ShaderEffect {
            id: ringView

            readonly property color accentColor: ThemeService.accent

            visible: root.view === "ring"
            anchors.centerIn: parent
            width: Math.min(area.width, area.height)
            height: width
            property size size: Qt.size(width, height)
            property real base: width * 0.3
            property real amp: width / 2 - 1.5 - base
            property vector4d color: Qt.vector4d(accentColor.r, accentColor.g, accentColor.b, 1)
            property vector4d v0: root.four(0)
            property vector4d v1: root.four(4)
            property vector4d v2: root.four(8)
            property vector4d v3: root.four(12)
            property vector4d v4: root.four(16)
            property vector4d v5: root.four(20)
            fragmentShader: `file://${Quickshell.shellPath("assets/shaders/ring.frag.qsb")}`
        }

        // The volume over the wave, the bars and the ring; a click mutes.
        Column {
            visible: root.view === "wave" || root.view === "bars" || root.view === "ring"
            x: root.view === "ring" ? (area.width - width) / 2 : 0
            y: root.view === "ring" ? (area.height - height) / 2 : 0

            IconButton {
                anchors.horizontalCenter: root.view === "ring" ? parent.horizontalCenter : undefined
                icon: Audio.outputIcon(root.sink)
                iconSize: "md"
                label: TranslationService.tr(root.sink?.muted ? "audio.unmute" : "audio.mute")
                onClicked: AudioService.toggleMute("sink")
            }

            TextLabel {
                anchors.horizontalCenter: root.view === "ring" ? parent.horizontalCenter : undefined
                mono: true
                text: `${Audio.percent(root.sink)} %`
            }
        }
    }

    // A mute button, a slider and the percentage for the output ("sink") or
    // the microphone ("source").
    component SoundRow: Row {
        id: soundRow

        property string kind: "sink"
        readonly property var device: soundRow.kind === "sink" ? AudioService.sink : AudioService.source

        visible: soundRow.device !== null
        spacing: ThemeService.spacingSm

        IconButton {
            id: mute

            anchors.verticalCenter: parent.verticalCenter
            icon: soundRow.kind === "sink" ? Audio.outputIcon(soundRow.device) : Audio.inputIcon(soundRow.device)
            iconSize: "md"
            label: TranslationService.tr(soundRow.device?.muted ? "audio.unmute" : "audio.mute")
            onClicked: AudioService.toggleMute(soundRow.kind)
        }

        Slider {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(40, soundRow.width - mute.width - percent.width - 2 * soundRow.spacing)
            enabled: Audio.known(soundRow.device)
            label: TranslationService.tr(soundRow.kind === "sink" ? "audio.outputVolume" : "audio.inputVolume")
            value: soundRow.device?.volume ?? 0
            onRequested: value => AudioService.setVolume(soundRow.kind, value)
        }

        TextLabel {
            id: percent

            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 3)
            horizontalAlignment: Text.AlignRight
            size: "sm"
            mono: true
            text: `${Audio.percent(soundRow.device)} %`
        }
    }
}
