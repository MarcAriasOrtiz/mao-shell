import QtQuick

// A button of the login screen: an icon, a text or both.
FocusScope {
    id: root

    required property var look
    property string icon: ""
    property string text: ""
    property string label: root.text
    property bool plain: true
    property real iconSize: root.look.u(20)
    readonly property bool lit: mouse.containsMouse || root.activeFocus

    signal clicked()

    implicitWidth: content.implicitWidth + 2 * (root.text === "" ? root.look.u(10) : root.look.u(12))
    implicitHeight: Math.max(root.look.u(38), root.iconSize + 2 * root.look.u(10))
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: root.label
    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()

    Rectangle {
        anchors.fill: parent
        radius: root.look.u(10)
        color: root.lit ? root.look.surfaceHovered : root.plain ? "transparent" : Qt.alpha(root.look.surfaceHovered, 0.6)
        border.width: root.activeFocus ? root.look.u(2) : 0
        border.color: root.look.primary

        Behavior on color {
            ColorAnimation {
                duration: root.look.motion ? 120 : 0
            }
        }
    }

    Row {
        id: content

        anchors.centerIn: parent
        spacing: root.look.u(8)

        GreeterIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            name: root.icon
            size: root.iconSize
            color: root.lit ? root.look.text : root.look.textMuted
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text !== ""
            text: root.text
            textFormat: Text.PlainText
            color: root.lit ? root.look.text : root.look.textMuted
            font.family: root.look.font
            font.pixelSize: root.look.u(14)
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
