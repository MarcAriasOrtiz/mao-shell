import Quickshell
import QtQuick
import qs.services.theme
import "../../modules/settings"

// Visual check of the font drop-down (P5-015): two pickers in a window, the
// upper one opens below its box and the lower one above it, opened in turn
// every few seconds. Not part of the shell: a development module, e.g.
//   scripts/run-nested.sh --temp-config --dev-module tests/visual/FontPickerPreview.qml
FloatingWindow {
    title: "mao-shell · FontPicker preview"
    implicitWidth: 720
    implicitHeight: 640
    color: ThemeService.surface
    visible: true

    FontPicker {
        id: upper

        x: 40
        y: 40
        width: 420
        label: "Interface"
        onRequested: family => upper.value = family
    }

    FontPicker {
        id: lower

        x: 260
        y: 560
        width: 420
        value: "monospace"
        fallback: "monospace"
        label: "Numbers"
        onRequested: family => lower.value = family
    }

    // Opens one of them every 4 s, the other one closed.
    Timer {
        property bool second: false

        interval: 4000
        running: true
        repeat: true
        onTriggered: {
            upper.close();
            lower.close();
            (second ? lower : upper).show();
            second = !second;
        }
    }
}
