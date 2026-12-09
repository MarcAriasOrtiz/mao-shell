pragma ComponentBehavior: Bound

import QtQuick
import qs.components.motion
import qs.components.buttons
import qs.components.text
import qs.services.audio
import qs.services.config
import qs.services.theme
import "audioWidgetLogic.js" as Logic
import "wheelLogic.js" as Wheel

// Speaker and microphone in the bar (COMPONENT_SPECS.md §11.2). A click on an
// icon toggles its mute; hovering opens the audio dashboard, and a click on the
// percentage pins it. The mouse wheel changes the speaker's volume, or the
// microphone's over its icon. Hidden while there is no audio.
//
// Settings: output, input, percent - whether each one is shown (default true);
//   step - volume change per wheel notch, in percent (default 5, 1..20).
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null
    // Its own buttons show hover and press (WidgetHost).
    readonly property bool hoverBackdrop: false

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
            iconTone: "bar"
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
            text: `${Math.round(outputShown.value)}${root.vertical ? "" : "%"}`
        }

        IconButton {
            id: micButton

            width: root.hasInput ? implicitWidth : 0
            visible: root.hasInput
            icon: Logic.inputIcon(AudioService.source)
            iconSize: "md"
            iconTone: "bar"
            label: TranslationService.tr(AudioService.source?.muted ? "audio.unmuteInput" : "audio.muteInput")
            onClicked: AudioService.toggleMute("source")
        }
    }

    SmoothNumber {
        id: outputShown

        target: Logic.percent(AudioService.sink)
        running: root.visible
    }

    WheelHandler {
        id: wheelInput

        property real rest: 0

        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const n = Wheel.notches(wheelInput.rest, Wheel.delta(event.angleDelta.x, event.angleDelta.y));
            wheelInput.rest = n.rest;
            const p = micButton.mapFromItem(root, wheelInput.point.position);
            const kind = root.hasInput && micButton.contains(p) ? "source" : "sink";
            const volume = Logic.wheelVolume(kind === "source" ? AudioService.source : AudioService.sink, n.steps, root.settings?.step ?? 5);
            if (volume !== null)
                AudioService.setVolume(kind, volume);
        }
    }

    TextMetrics {
        id: widest

        font.family: ThemeService.fontMono
        font.pixelSize: ThemeService.textSize
        text: root.vertical ? "100" : "100%"
    }
}
