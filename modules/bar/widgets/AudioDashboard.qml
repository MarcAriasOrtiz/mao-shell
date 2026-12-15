pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.text
import qs.services.audio
import qs.services.config
import qs.services.theme
import "audioWidgetLogic.js" as Logic

// Audio dashboard (COMPONENT_SPECS.md §11.3): output dial, input slider, mute
// and device selection. It shows what AudioService reports and only asks.
//
// Sound ring (P5-023, Settings → Sound: "Volume dial", "Sound ring"): while
// sound plays, a ring inside the output dial moves with it (ring.frag, the
// same cava data as the bottom bar's wave), in the palette's accent, under
// the dial's number and icon; without the dial it takes the dial's place.
// It takes no input.
Column {
    id: root

    readonly property int contentWidth: Math.round(360 * ThemeService.uiScale)

    width: root.contentWidth
    spacing: ThemeService.spacingLg

    // Device choice; the list is read by index so a volume change does not
    // rebuild the rows.
    component Devices: Column {
        id: list

        property string kind: "sink"
        property var devices: []
        property string emptyText: ""

        width: root.contentWidth

        TextLabel {
            visible: list.devices.length === 0
            width: parent.width
            text: list.emptyText
            tone: "muted"
        }

        Repeater {
            model: list.devices.length

            delegate: OptionRow {
                required property int index
                readonly property var device: list.devices[index] ?? null

                width: list.width
                text: device?.description ?? ""
                selected: device?.isDefault ?? false
                onClicked: {
                    if (device !== null && !device.isDefault)
                        AudioService.setDefault(list.kind, device.name);
                }
            }
        }
    }

    TextLabel {
        visible: !AudioService.available
        width: parent.width
        text: TranslationService.tr("audio.unavailable")
        tone: "muted"
    }

    Column {
        visible: AudioService.available
        spacing: ThemeService.spacing

        TextLabel {
            text: TranslationService.tr("audio.output")
            font.bold: true
        }

        Item {
            id: output

            // Settings → Sound: the volume dial and the sound ring, each can
            // be off. Without the dial the ring takes its whole place; with
            // neither, only the number and the mute button stay.
            readonly property bool showDial: ConfigService.values.audio?.dial ?? true
            readonly property bool showRing: ConfigService.values.audio?.ring ?? true

            width: root.contentWidth
            height: output.showDial || output.showRing ? dial.height : bare.implicitHeight
            visible: AudioService.sink !== null

            // The ring's consumer of the sound data, while the panel is open.
            VisualizerConsumer {
                active: output.showRing
            }

            ShaderEffect {
                id: ring

                readonly property color accentColor: ThemeService.accent

                function four(k: int): vector4d {
                    const v = VisualizerService.values;
                    return Qt.vector4d(v[k] ?? 0, v[k + 1] ?? 0, v[k + 2] ?? 0, v[k + 3] ?? 0);
                }

                visible: VisualizerService.running && output.showRing
                anchors.centerIn: dial
                // Inside the dial's arc, round its number and icon; the
                // dial's whole place without it.
                width: output.showDial ? 2 * (dial.arcRadius - dial.thickness / 2 - 3) : dial.width
                height: width
                property size size: Qt.size(width, height)
                property real base: width * 0.3
                property real amp: width / 2 - 1.5 - base
                property vector4d color: Qt.vector4d(accentColor.r, accentColor.g, accentColor.b, 1)
                property vector4d v0: four(0)
                property vector4d v1: four(4)
                property vector4d v2: four(8)
                property vector4d v3: four(12)
                property vector4d v4: four(16)
                property vector4d v5: four(20)
                fragmentShader: `file://${Quickshell.shellPath("assets/shaders/ring.frag.qsb")}`
            }

            Dial {
                id: dial

                visible: output.showDial
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(168 * ThemeService.uiScale)
                height: Math.round(168 * ThemeService.uiScale)
                enabled: Logic.known(AudioService.sink)
                label: TranslationService.tr("audio.outputVolume")
                value: AudioService.sink?.volume ?? 0
                onRequested: value => AudioService.setVolume("sink", value)

                IconButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    icon: Logic.outputIcon(AudioService.sink)
                    label: TranslationService.tr(AudioService.sink?.muted ? "audio.unmute" : "audio.mute")
                    onClicked: AudioService.toggleMute("sink")
                }
            }

            // Without the dial: its number and mute button alone.
            Column {
                id: bare

                visible: !output.showDial
                anchors.centerIn: output.showRing ? dial : parent
                spacing: ThemeService.spacingSm

                TextLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: "lg"
                    mono: true
                    text: `${Logic.percent(AudioService.sink)} %`
                }

                IconButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    icon: Logic.outputIcon(AudioService.sink)
                    label: TranslationService.tr(AudioService.sink?.muted ? "audio.unmute" : "audio.mute")
                    onClicked: AudioService.toggleMute("sink")
                }
            }

            TextLabel {
                anchors.horizontalCenter: dial.horizontalCenter
                anchors.bottom: output.showDial || output.showRing ? dial.bottom : bare.bottom
                visible: (AudioService.sink?.muted ?? false) && (output.showDial || output.showRing)
                text: TranslationService.tr("audio.muted")
                size: "sm"
                tone: "muted"
            }
        }

        Devices {
            kind: "sink"
            devices: AudioService.sinks
            emptyText: TranslationService.tr("audio.noOutput")
        }
    }

    Column {
        visible: AudioService.available
        spacing: ThemeService.spacing

        TextLabel {
            text: TranslationService.tr("audio.input")
            font.bold: true
        }

        Item {
            width: root.contentWidth
            height: mic.height
            visible: AudioService.source !== null

            IconButton {
                id: mic

                icon: Logic.inputIcon(AudioService.source)
                label: TranslationService.tr(AudioService.source?.muted ? "audio.unmuteInput" : "audio.muteInput")
                onClicked: AudioService.toggleMute("source")
            }

            Slider {
                anchors.left: mic.right
                anchors.leftMargin: ThemeService.spacing
                anchors.right: level.left
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                enabled: Logic.known(AudioService.source)
                label: TranslationService.tr("audio.inputVolume")
                value: AudioService.source?.volume ?? 0
                onRequested: value => AudioService.setVolume("source", value)
            }

            TextLabel {
                id: level

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: widest.advanceWidth
                horizontalAlignment: Text.AlignRight
                mono: true
                tone: AudioService.source?.muted ? "muted" : "normal"
                text: `${Logic.percent(AudioService.source)} %`

                TextMetrics {
                    id: widest

                    font.family: ThemeService.fontMono
                    font.pixelSize: ThemeService.textSize
                    text: "100 %"
                }
            }
        }

        Devices {
            kind: "source"
            devices: AudioService.sources
            emptyText: TranslationService.tr("audio.noInput")
        }
    }
}
