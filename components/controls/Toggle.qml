import QtQuick
import qs.components.icons
import qs.components.motion
import qs.components.text
import qs.services.theme
import "../buttons/buttonLogic.js" as Logic

// On/off switch.
//
// Properties:
//   checked: the reported state. The toggle never changes it: bind it to the
//            service that owns the state.
//   busy:    false (default). true while a request has not been confirmed;
//            input is ignored and the knob waits in the middle.
//   text:    visible label, also the accessible name.
//   label:   accessible name when there is no visible text.
// Signal: requested(value) - the state the user asks for.
//
// On and off differ by knob position and check mark, not only by colour.
// Keyboard: Tab, then Space, Enter or Return.
Item {
    id: root

    property bool checked: false
    property bool busy: false
    property string text: ""
    property string label: ""

    signal requested(value: bool)

    implicitWidth: track.width + (root.text === "" ? 0 : ThemeService.spacing + textLabel.implicitWidth)
    implicitHeight: Math.max(track.height, textLabel.implicitHeight)
    activeFocusOnTab: root.enabled
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    Accessible.role: Accessible.CheckBox
    Accessible.name: root.text !== "" ? root.text : root.label
    Accessible.checkable: true
    Accessible.checked: root.checked
    Accessible.focusable: root.enabled
    Accessible.onToggleAction: root.activate()
    Accessible.onPressAction: root.activate()

    function activate() {
        if (Logic.canActivate(root.enabled, root.busy))
            root.requested(!root.checked);
    }

    Rectangle {
        id: track

        width: Math.round(height * 1.8)
        height: Math.round(ThemeService.textSize * 1.7)
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        // On: the track filled with `primary`, so it reads at a glance.
        color: root.checked ? (pointer.containsMouse ? Qt.lighter(ThemeService.primary, 1.12) : ThemeService.primary)
            : pointer.containsMouse ? ThemeService.surfaceHovered : ThemeService.surfaceElevated
        border.width: root.checked ? 0 : 1
        border.color: ThemeService.textMuted

        Behavior on color {
            ColorFade {}
        }

        Rectangle {
            id: knob

            readonly property int inset: 4

            width: parent.height - 2 * inset
            height: width
            anchors.verticalCenter: parent.verticalCenter
            x: root.busy ? (track.width - width) / 2 : root.checked ? track.width - width - inset : inset
            radius: width / 2
            color: ThemeService.surface
            border.width: root.checked ? 0 : 2
            border.color: ThemeService.textMuted

            Behavior on x {
                MoveAnimation { speed: "fast" }
            }

            // The knob is the surface colour on the `primary` track: the
            // contrast of `primary` on `surface` is guaranteed by the theme.
            Icon {
                anchors.centerIn: parent
                width: parent.width * 0.8
                height: width
                name: root.checked && !root.busy ? "check" : ""
                tone: "primary"
            }
        }

        FocusRing {
            shown: root.activeFocus
            radius: track.radius + ThemeService.focusRingWidth * 2
        }
    }

    TextLabel {
        id: textLabel

        anchors.left: track.right
        anchors.leftMargin: ThemeService.spacing
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.text !== ""
        text: root.text
        tone: root.enabled ? "normal" : "disabled"
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        enabled: Logic.canActivate(root.enabled, root.busy)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
    }

    Keys.onPressed: event => {
        if (!event.isAutoRepeat && Logic.isActivationKey(event.key, { enter: Qt.Key_Enter, ret: Qt.Key_Return, space: Qt.Key_Space })) {
            event.accepted = true;
            root.activate();
        }
    }
}
