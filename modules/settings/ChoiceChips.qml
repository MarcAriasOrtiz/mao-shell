pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.services.theme

// A choice among a few or many options as a wrapping row of buttons (P5-018:
// the parts of an activity profile). The chosen one is emphasized and marked
// with a check, so it is not shown by colour alone.
//
// Properties: options [{ value, text }], selected (the owner's value).
// Signal: chosen(value).
Flow {
    id: root

    property var options: []
    property string selected: ""

    signal chosen(string value)

    spacing: ThemeService.spacingSm

    Repeater {
        model: root.options

        ActionButton {
            required property var modelData

            emphasized: modelData.value === root.selected
            text: modelData.value === root.selected ? `✓ ${modelData.text}` : modelData.text
            onClicked: root.chosen(modelData.value)
        }
    }
}
