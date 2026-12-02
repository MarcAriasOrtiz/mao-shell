pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.audio
import qs.services.config
import qs.services.theme
import "audioWidgetLogic.js" as Logic

// Speaker and microphone in the bar (COMPONENT_SPECS.md §11.2). A click on an
// icon toggles its mute; hovering opens the audio dashboard, and a click on the
// percentage pins it. Hidden while there is no audio.
//
// Settings: output, input, percent - whether each one is shown (default true).
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        AudioDashboard {}
    }

    readonly property bool hasOutput: AudioService.sink !== null && (root.settings?.output ?? true)
    readonly property bool hasInput: AudioService.source !== null && (root.settings?.input ?? true)

    width: root.hasOutput || root.hasInput ? grid.implicitWidth : 0
    height: root.hasOutput || root.hasInput ? grid.implicitHeight : 0

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        IconButton {
            // Also the width: a hidden widget gets no visibility changes, and
            // the grid would keep ignoring it.
            width: root.hasOutput ? implicitWidth : 0
            visible: root.hasOutput
            icon: Logic.outputIcon(AudioService.sink)
            iconSize: "md"
            label: TranslationService.tr(AudioService.sink?.muted ? "audio.unmute" : "audio.mute")
            onClicked: AudioService.toggleMute("sink")
        }

        TextLabel {
            readonly property bool shown: root.hasOutput && (root.settings?.percent ?? true)

            visible: shown
            // The width of "100%", so the bar does not move.
            width: shown ? widest.advanceWidth : 0
            horizontalAlignment: root.vertical ? Text.AlignHCenter : Text.AlignLeft
            mono: true
            tone: AudioService.sink?.muted ? "muted" : "normal"
            text: `${Logic.percent(AudioService.sink)}${root.vertical ? "" : "%"}`
        }

        IconButton {
            width: root.hasInput ? implicitWidth : 0
            visible: root.hasInput
            icon: Logic.inputIcon(AudioService.source)
            iconSize: "md"
            label: TranslationService.tr(AudioService.source?.muted ? "audio.unmuteInput" : "audio.muteInput")
            onClicked: AudioService.toggleMute("source")
        }
    }

    TextMetrics {
        id: widest

        font.family: ThemeService.fontMono
        font.pixelSize: ThemeService.textSize
        text: root.vertical ? "100" : "100%"
    }
}
