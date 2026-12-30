import QtQuick
import qs.services.theme

// A button of the assistant's screen: a word between brackets, in the colours
// of the screen (assistantLook.js). `filled` for the main one.
//
// Signals: clicked() - pointer, or Enter, Return or Space while focused.
Item {
    id: root

    property string text: ""
    property string label: root.text
    property bool filled: false
    required property var colours

    signal clicked()

    readonly property bool lit: pointer.containsMouse || root.activeFocus

    implicitWidth: caption.implicitWidth + ThemeService.spacing
    implicitHeight: caption.implicitHeight + ThemeService.spacingSm
    activeFocusOnTab: root.enabled
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: root.label
    Accessible.onPressAction: root.clicked()

    Rectangle {
        anchors.fill: parent
        radius: ThemeService.radiusSm
        color: root.filled || root.lit ? root.colours.main : "transparent"
        border.width: root.activeFocus ? ThemeService.focusRingWidth : 0
        border.color: root.colours.light
    }

    Text {
        id: caption

        anchors.centerIn: parent
        text: `[${root.text}]`
        textFormat: Text.PlainText
        color: root.filled || root.lit ? root.colours.back : root.colours.main
        font.family: ThemeService.fontMono
        font.pixelSize: ThemeService.textSizeSm
        font.bold: root.filled
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Keys.onPressed: event => {
        if ([Qt.Key_Enter, Qt.Key_Return, Qt.Key_Space].includes(event.key) && !event.isAutoRepeat) {
            event.accepted = true;
            root.clicked();
        }
    }
}
