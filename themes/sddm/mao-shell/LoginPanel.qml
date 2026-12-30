pragma ComponentBehavior: Bound

import QtQuick
import "greeterLogic.js" as Logic

// Over the wallpaper: the clock, the date, the user and the password at the
// left; the session, the keyboard layout and the power actions at the bottom
// right.
FocusScope {
    id: root

    required property var look
    property string userName: ""
    property string userTitle: ""
    property int userCount: 1
    property string sessionName: ""
    property int sessionCount: 1
    // "" with a single layout.
    property string layoutName: ""
    property bool capsLock: false
    property bool busy: false
    property string message: ""
    property bool canSuspend: false
    property bool canReboot: false
    property bool canPowerOff: false
    // The icon under the pointer or with the focus; its name shows above.
    property GreeterButton pointed: null
    readonly property string named: root.pointed?.label ?? ""

    signal login(string password)
    signal nextUser()
    signal nextSession()
    signal nextLayout()
    signal power(string action)

    function point(button, lit) {
        if (lit)
            root.pointed = button;
        else if (root.pointed === button)
            root.pointed = null;
    }

    function refuse() {
        password.refuse();
        password.forceActiveFocus();
    }

    property date now: new Date()

    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Column {
        id: middle

        anchors.left: parent.left
        anchors.leftMargin: Math.min(root.look.u(110), root.width * 0.06)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(root.look.u(480), root.width * 0.4)
        spacing: root.look.u(6)

        Text {
            width: parent.width
            text: root.now.toLocaleTimeString(root.look.locale, "HH:mm")
            color: root.look.text
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: root.look.u(40)
            font.family: root.look.fontMono
            font.pixelSize: root.look.u(150)
            font.weight: Font.DemiBold
        }

        Text {
            width: parent.width
            text: `${Logic.capitalized(root.now.toLocaleDateString(root.look.locale, "dddd"))}, ${root.now.toLocaleDateString(root.look.locale, root.look.tr("dateFormat"))}`
            color: root.look.text
            wrapMode: Text.Wrap
            font.family: root.look.font
            font.pixelSize: root.look.u(24)
        }

        Item {
            width: 1
            height: root.look.u(24)
        }

        GreeterButton {
            look: root.look
            x: -root.look.u(12)
            visible: root.userTitle !== ""
            enabled: root.userCount > 1
            activeFocusOnTab: root.userCount > 1
            text: root.userTitle
            icon: root.userCount > 1 ? "refresh" : ""
            label: `${root.look.tr("user")}: ${root.userTitle}`
            onClicked: root.nextUser()
        }

        PasswordField {
            id: password

            width: Math.min(parent.width, root.look.u(380))
            look: root.look
            focus: true
            busy: root.busy
            placeholder: root.look.tr(root.busy ? "checking" : "password")
            onAccepted: typed => root.login(typed)
        }

        // Always takes its line, so nothing moves when it shows.
        Text {
            width: parent.width
            topPadding: root.look.u(4)
            text: root.message !== "" ? root.message : root.capsLock ? root.look.tr("capsLock") : " "
            textFormat: Text.PlainText
            color: root.message !== "" ? root.look.error : root.look.textMuted
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.family: root.look.font
            font.pixelSize: root.look.u(13)
            Accessible.role: Accessible.AlertMessage
            Accessible.name: text
        }
    }

    // On their own surface, readable over any wallpaper.
    Rectangle {
        id: bar

        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.look.u(36)
        width: actions.implicitWidth + 2 * root.look.u(8)
        height: actions.implicitHeight + 2 * root.look.u(6)
        visible: actions.implicitWidth > 0
        radius: root.look.u(16)
        color: Qt.alpha(root.look.surface, Math.max(0.7, root.look.opacity))
        border.width: Math.max(1, root.look.u(1))
        border.color: root.look.border

        Row {
            id: actions

            anchors.centerIn: parent
            spacing: root.look.u(4)

            GreeterButton {
                id: sessionButton

                objectName: "session"
                anchors.verticalCenter: parent.verticalCenter
                look: root.look
                visible: root.sessionName !== ""
                enabled: root.sessionCount > 1
                icon: "windows"
                label: `${root.look.tr("session")}: ${root.sessionName}`
                onLitChanged: root.point(sessionButton, sessionButton.lit)
                onClicked: root.nextSession()
            }

            GreeterButton {
                anchors.verticalCenter: parent.verticalCenter
                look: root.look
                visible: root.layoutName !== ""
                icon: "keyboard"
                text: root.layoutName
                label: `${root.look.tr("layout")}: ${root.layoutName}`
                onClicked: root.nextLayout()
            }

            Repeater {
                model: [
                    { action: "suspend", icon: "suspend", shown: root.canSuspend },
                    { action: "reboot", icon: "reboot", shown: root.canReboot },
                    { action: "powerOff", icon: "power", shown: root.canPowerOff }
                ]

                GreeterButton {
                    id: powerButton

                    required property var modelData

                    look: root.look
                    visible: powerButton.modelData.shown
                    icon: powerButton.modelData.icon
                    iconSize: root.look.u(36)
                    label: root.look.tr(powerButton.modelData.action)
                    onLitChanged: root.point(powerButton, powerButton.lit)
                    onClicked: root.power(powerButton.modelData.action)
                }
            }
        }
    }

    Rectangle {
        anchors.right: bar.right
        anchors.bottom: bar.top
        anchors.bottomMargin: root.look.u(8)
        width: name.implicitWidth + 2 * root.look.u(12)
        height: name.implicitHeight + 2 * root.look.u(6)
        visible: root.named !== ""
        radius: root.look.u(10)
        color: bar.color

        Text {
            id: name

            anchors.centerIn: parent
            text: root.named
            color: root.look.text
            font.family: root.look.font
            font.pixelSize: root.look.u(14)
        }
    }
}
