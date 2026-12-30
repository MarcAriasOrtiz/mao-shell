pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.motion
import qs.components.text
import qs.services.theme

// An exclusive choice of a dashboard tile (P5-028): its options as chips in
// a grid of `columns`, filling the given width and height; the selected one
// filled with `primary`, in bold and with a dot, so not shown by colour
// alone. The control never changes `selected`: bind it to the owner.
//
// Properties: options ([{ value, text }]), selected, columns, label (the
// group's accessible name). Signal: chosen(value).
// Keyboard: Tab reaches each chip; Space, Enter or Return choose it.
Grid {
    id: root

    property var options: []
    property string selected: ""
    property string label: ""
    readonly property int rowCount: Math.max(1, Math.ceil(root.options.length / root.columns))

    signal chosen(string value)

    columns: 4
    spacing: ThemeService.spacingSm

    Accessible.role: Accessible.Grouping
    Accessible.name: root.label

    Repeater {
        model: root.options

        Item {
            id: chip

            required property var modelData
            readonly property bool current: chip.modelData.value === root.selected

            width: Math.floor((root.width - (root.columns - 1) * root.spacing) / root.columns)
            height: Math.max(ThemeService.textSize * 1.6, Math.floor((root.height - (root.rowCount - 1) * root.spacing) / root.rowCount))
            activeFocusOnTab: true

            Accessible.role: Accessible.RadioButton
            Accessible.name: chip.modelData.text
            Accessible.checkable: true
            Accessible.checked: chip.current
            Accessible.onPressAction: root.chosen(chip.modelData.value)

            Keys.onReturnPressed: root.chosen(chip.modelData.value)
            Keys.onEnterPressed: root.chosen(chip.modelData.value)
            Keys.onSpacePressed: root.chosen(chip.modelData.value)

            Rectangle {
                id: face

                anchors.fill: parent
                radius: ThemeService.radius
                color: chip.current ? ThemeService.primary : pointer.containsMouse ? ThemeService.surfaceHovered : ThemeService.surface

                Behavior on color {
                    ColorFade {}
                }
            }

            FocusRing {
                shown: chip.activeFocus
                radius: face.radius
            }

            Row {
                anchors.centerIn: parent
                spacing: ThemeService.spacingSm

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: chip.current
                    width: 6
                    height: 6
                    radius: 3
                    color: ThemeService.surface
                }

                TextLabel {
                    width: Math.min(implicitWidth, chip.width - 2 * ThemeService.spacingSm - 12)
                    elide: Text.ElideRight
                    size: "sm"
                    font.bold: chip.current
                    color: chip.current ? ThemeService.surface : ThemeService.text
                    text: chip.modelData.text
                }
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.chosen(chip.modelData.value)
            }
        }
    }
}
