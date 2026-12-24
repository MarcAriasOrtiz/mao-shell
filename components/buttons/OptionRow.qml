import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.theme
import "buttonLogic.js" as Logic

// One choice of a short exclusive list (devices, players).
//
// Properties: text, detail (muted, below it), selected. The selected one has a
// check mark and bold text. Signal: clicked() - pointer, or Enter/Return/Space
// while focused. It only asks; the owner of the list changes `selected`.
Item {
    id: root

    property string text: ""
    property string detail: ""
    property bool selected: false

    signal clicked()

    implicitWidth: Math.round(200 * ThemeService.uiScale)
    implicitHeight: labels.implicitHeight + 2 * ThemeService.spacingSm
    activeFocusOnTab: root.enabled
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    Accessible.role: Accessible.RadioButton
    Accessible.name: root.text
    Accessible.description: root.detail
    Accessible.checkable: true
    Accessible.checked: root.selected
    Accessible.onPressAction: root.clicked()

    Rectangle {
        anchors.fill: parent
        radius: ThemeService.radiusSm
        color: pointer.containsMouse ? ThemeService.surfaceHovered : "transparent"
    }

    Icon {
        id: mark

        anchors.left: parent.left
        anchors.leftMargin: ThemeService.spacingSm
        anchors.verticalCenter: parent.verticalCenter
        name: "check"
        visible: root.selected
    }

    Column {
        id: labels

        anchors.left: mark.right
        anchors.leftMargin: ThemeService.spacing
        anchors.right: parent.right
        anchors.rightMargin: ThemeService.spacingSm
        anchors.verticalCenter: parent.verticalCenter

        TextLabel {
            width: parent.width
            text: root.text
            font.bold: root.selected
        }

        TextLabel {
            width: parent.width
            visible: root.detail !== ""
            text: root.detail
            size: "sm"
            tone: "muted"
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: ThemeService.radiusSm
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Keys.onPressed: event => {
        if (Logic.isActivationKey(event.key, { enter: Qt.Key_Enter, ret: Qt.Key_Return, space: Qt.Key_Space }) && !event.isAutoRepeat) {
            event.accepted = true;
            root.clicked();
        }
    }
}
