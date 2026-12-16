import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.theme

// Single-line text input.
//
// Properties:
//   text:        the text being edited.
//   placeholder: shown while empty; also the accessible name unless `label` is
//                set.
//   label:       accessible name.
//   icon:        icon name at the start ("" for none).
//   secret:      true hides the characters; selection copying is then off.
//   error:       a message: adds an error icon, an outline and the message.
//   scaling:     1 (default), multiplies the text and icon sizes.
// Signals: accepted() - Enter or Return; edited() - the user changed the text.
//
// Escape is not handled here: it belongs to the surface.
FocusScope {
    id: root

    property alias text: input.text
    property string placeholder: ""
    property real scaling: 1
    property string label: ""
    property string icon: ""
    property bool secret: false
    property string error: ""
    property alias maximumLength: input.maximumLength

    signal accepted()
    signal edited()

    implicitWidth: Math.round(240 * ThemeService.uiScale)
    implicitHeight: box.height + (root.error === "" ? 0 : ThemeService.spacingSm + message.implicitHeight)
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    function clear() {
        input.clear();
    }

    function selectAll() {
        input.selectAll();
    }

    Rectangle {
        id: box

        width: parent.width
        height: input.implicitHeight + 2 * ThemeService.spacing
        radius: ThemeService.radius
        color: ThemeService.surfaceElevated
        border.width: root.error !== "" ? 2 : 1
        border.color: root.error !== "" ? ThemeService.error : hover.hovered ? ThemeService.textMuted : ThemeService.border

        HoverHandler {
            id: hover

            cursorShape: Qt.IBeamCursor
        }

        TapHandler {
            onTapped: input.forceActiveFocus()
        }

        Icon {
            id: startIcon

            anchors.left: parent.left
            anchors.leftMargin: ThemeService.spacingMd
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            width: visible ? implicitWidth : 0
            name: root.icon
            scaling: root.scaling
            tone: "muted"
        }

        TextInput {
            id: input

            anchors.left: startIcon.right
            anchors.leftMargin: root.icon !== "" ? ThemeService.spacing : 0
            anchors.right: errorIcon.left
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            focus: true
            activeFocusOnTab: root.enabled
            clip: true
            selectByMouse: true
            color: ThemeService.text
            selectionColor: ThemeService.primary
            selectedTextColor: ThemeService.surface
            font.family: ThemeService.font
            font.pixelSize: Math.round(ThemeService.textSize * root.scaling)
            echoMode: root.secret ? TextInput.Password : TextInput.Normal
            maximumLength: 1024

            Accessible.role: Accessible.EditableText
            Accessible.name: root.label !== "" ? root.label : root.placeholder
            Accessible.description: root.error
            Accessible.passwordEdit: root.secret

            onAccepted: root.accepted()
            onTextEdited: root.edited()
        }

        TextLabel {
            anchors.fill: input
            visible: input.text === "" && input.preeditText === ""
            text: root.placeholder
            font.pixelSize: input.font.pixelSize
            elide: Text.ElideRight
            tone: "muted"
        }

        Icon {
            id: errorIcon

            anchors.right: parent.right
            anchors.rightMargin: visible ? ThemeService.spacingMd : 0
            anchors.verticalCenter: parent.verticalCenter
            visible: root.error !== ""
            width: visible ? implicitWidth : 0
            name: "error"
            tone: "error"
        }

        FocusRing {
            shown: input.activeFocus
            always: true
            radius: box.radius + ThemeService.focusRingWidth * 2
        }
    }

    TextLabel {
        id: message

        anchors.top: box.bottom
        anchors.topMargin: ThemeService.spacingSm
        width: parent.width
        visible: root.error !== ""
        size: "sm"
        text: root.error
    }
}
