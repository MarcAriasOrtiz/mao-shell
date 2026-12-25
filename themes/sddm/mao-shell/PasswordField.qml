import QtQuick

// The password: Enter sends it, Escape clears it. The text is never kept.
FocusScope {
    id: root

    required property var look
    required property string placeholder
    property bool busy: false

    signal accepted(string password)

    function clear() {
        input.clear();
    }

    // Shakes: the password was wrong.
    function refuse() {
        if (root.look.motion)
            shake.restart();
    }

    implicitHeight: root.look.u(46)

    transform: Translate {
        id: offset
    }

    SequentialAnimation {
        id: shake

        NumberAnimation { target: offset; property: "x"; to: root.look.u(9); duration: 50 }
        NumberAnimation { target: offset; property: "x"; to: -root.look.u(7); duration: 80 }
        NumberAnimation { target: offset; property: "x"; to: root.look.u(4); duration: 70 }
        NumberAnimation { target: offset; property: "x"; to: 0; duration: 60 }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.look.u(12)
        color: Qt.alpha(root.look.surfaceHovered, 0.7)
        border.width: input.activeFocus ? root.look.u(2) : 1
        border.color: input.activeFocus ? root.look.primary : root.look.border
    }

    GreeterIcon {
        id: lock

        anchors.left: parent.left
        anchors.leftMargin: root.look.u(14)
        anchors.verticalCenter: parent.verticalCenter
        name: "lock"
        size: root.look.u(18)
        color: root.look.textMuted
    }

    TextInput {
        id: input

        anchors.left: lock.right
        anchors.right: send.left
        anchors.leftMargin: root.look.u(12)
        anchors.verticalCenter: parent.verticalCenter
        focus: true
        activeFocusOnTab: true
        enabled: !root.busy
        clip: true
        echoMode: TextInput.Password
        passwordCharacter: "●"
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
        color: root.look.text
        selectionColor: root.look.primary
        selectedTextColor: root.look.surface
        font.family: root.look.font
        font.pixelSize: root.look.u(15)
        Accessible.role: Accessible.EditableText
        Accessible.name: root.placeholder
        Keys.onEscapePressed: input.clear()
        onAccepted: root.send()
    }

    function send() {
        const typed = input.text;
        input.clear();
        root.accepted(typed);
    }

    Text {
        anchors.left: input.left
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text === ""
        text: root.placeholder
        color: root.look.textMuted
        font.family: root.look.font
        font.pixelSize: root.look.u(14)
    }

    GreeterButton {
        id: send

        look: root.look
        anchors.right: parent.right
        anchors.rightMargin: root.look.u(4)
        anchors.verticalCenter: parent.verticalCenter
        icon: "chevron-right"
        label: root.look.tr("login")
        enabled: !root.busy
        onClicked: root.send()
    }
}
