pragma ComponentBehavior: Bound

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
Column {
    id: root

    readonly property int contentWidth: 360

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
            width: root.contentWidth
            height: dial.height
            visible: AudioService.sink !== null

            Dial {
                id: dial

                anchors.horizontalCenter: parent.horizontalCenter
                width: 168
                height: 168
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

            TextLabel {
                anchors.horizontalCenter: dial.horizontalCenter
                anchors.bottom: dial.bottom
                visible: AudioService.sink?.muted ?? false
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
