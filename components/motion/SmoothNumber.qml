import QtQuick
import qs.services.theme

// A number shown on screen that moves to a new value instead of jumping
// (P5-003): volume, metrics, counts. Bind `target` and show `value` (rounded
// as needed). Instant below the "full" motion level and while `running` is
// false (for example while the item showing it is not visible).
//
//   SmoothNumber { id: shown; target: AudioService.sink.volume * 100; running: root.visible }
//   text: Math.round(shown.value)
QtObject {
    id: root

    property real target: 0
    property bool running: true
    property real value: root.target

    Behavior on value {
        enabled: root.running && ThemeService.moving

        NumberAnimation {
            duration: ThemeService.durationSlow
            easing.type: Easing.OutCubic
        }
    }
}
