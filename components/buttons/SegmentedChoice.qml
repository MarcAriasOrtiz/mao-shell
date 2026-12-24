pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.motion
import qs.components.text
import qs.services.theme

// A short exclusive choice as one row of joined segments (settings choices).
// The selected segment is filled with `primary` and has a check mark and bold
// text, so it is not shown by colour alone.
//
// Properties:
//   options:  [{ value, text }].
//   selected: the value of the selected option. The control never changes
//             it: bind it to the owner of the state.
//   label:    accessible name of the group.
//   fits:     read only; false when the row is wider than `width` allows
//             (the owner can show a list instead); the row is then drawn
//             smaller, so that it never leaves its place.
// Signal: chosen(value) - the option the user asks for.
//
// Keyboard: Tab reaches the group; Left/Right (or Up/Down) choose the
// previous or next option; Home and End the first and last.
FocusScope {
    id: root

    property var options: []
    property string selected: ""
    property string label: ""
    readonly property bool fits: row.implicitWidth <= root.width || root.width <= 0

    signal chosen(string value)

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    transformOrigin: Item.TopLeft
    scale: root.fits ? 1 : root.width / row.implicitWidth
    activeFocusOnTab: root.enabled
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    Accessible.role: Accessible.Grouping
    Accessible.name: root.label

    function choose(step: int) {
        const values = root.options.map(o => o.value);
        const i = values.indexOf(root.selected);
        const next = step === -2 ? 0 : step === 2 ? values.length - 1 : Math.max(0, Math.min(values.length - 1, (i < 0 ? 0 : i) + step));
        if (values.length > 0 && values[next] !== root.selected)
            root.chosen(values[next]);
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
            root.choose(-1);
        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down)
            root.choose(1);
        else if (event.key === Qt.Key_Home)
            root.choose(-2);
        else if (event.key === Qt.Key_End)
            root.choose(2);
        else
            return;
        event.accepted = true;
    }

    Rectangle {
        id: track

        anchors.fill: row
        radius: ThemeService.radiusPill
        color: ThemeService.surfaceElevated
        border.width: 1
        border.color: ThemeService.border

        FocusRing {
            shown: root.activeFocus
            radius: track.radius + ThemeService.focusRingWidth * 2
        }
    }

    Row {
        id: row

        padding: 3
        spacing: 2

        Repeater {
            model: root.options

            Item {
                id: segment

                required property var modelData
                readonly property bool on: segment.modelData.value === root.selected

                implicitWidth: content.implicitWidth + 2 * ThemeService.spacingMd
                implicitHeight: Math.round(ThemeService.textSize * 2.2)
                width: implicitWidth
                height: implicitHeight

                Accessible.role: Accessible.RadioButton
                Accessible.name: segment.modelData.text
                Accessible.checkable: true
                Accessible.checked: segment.on
                Accessible.onPressAction: root.chosen(segment.modelData.value)

                Rectangle {
                    anchors.fill: parent
                    radius: ThemeService.radiusPill
                    color: segment.on ? ThemeService.primary : pointer.containsMouse ? ThemeService.surfaceHovered : "transparent"

                    Behavior on color {
                        ColorFade {}
                    }
                }

                Row {
                    id: content

                    anchors.centerIn: parent
                    spacing: ThemeService.spacingSm

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: segment.on
                        name: "check"
                        size: "sm"
                        tone: "surface"
                    }

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        text: segment.modelData.text
                        font.bold: segment.on
                        color: segment.on ? ThemeService.surface : ThemeService.text
                    }
                }

                MouseArea {
                    id: pointer

                    anchors.fill: parent
                    enabled: root.enabled
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.forceActiveFocus();
                        if (!segment.on)
                            root.chosen(segment.modelData.value);
                    }
                }
            }
        }
    }
}
