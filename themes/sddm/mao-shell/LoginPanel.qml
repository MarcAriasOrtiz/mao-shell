pragma ComponentBehavior: Bound

import QtQuick
import "greeterLogic.js" as Logic

// The widened left bar: the greeting, the clock, the user, the password and,
// at the bottom, the session, the keyboard layout and the power actions.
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

    signal login(string password)
    signal nextUser()
    signal nextSession()
    signal nextLayout()
    signal power(string action)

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
        anchors.right: parent.right
        anchors.margins: root.look.u(36)
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -root.look.u(30)
        spacing: root.look.u(6)

        Text {
            width: parent.width
            text: root.look.tr(Logic.greeting(root.now.getHours()))
            color: root.look.primary
            font.family: root.look.font
            font.pixelSize: root.look.u(18)
            font.weight: Font.DemiBold
        }

        Text {
            width: parent.width
            text: root.now.toLocaleTimeString(root.look.locale, "HH:mm")
            color: root.look.text
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: root.look.u(40)
            font.family: root.look.fontMono
            font.pixelSize: root.look.u(104)
            font.weight: Font.DemiBold
        }

        Text {
            width: parent.width
            text: `${Logic.capitalized(root.now.toLocaleDateString(root.look.locale, "dddd"))}, ${root.now.toLocaleDateString(root.look.locale, root.look.tr("dateFormat"))}`
            color: root.look.textMuted
            wrapMode: Text.Wrap
            font.family: root.look.font
            font.pixelSize: root.look.u(18)
        }

        Item {
            width: 1
            height: root.look.u(34)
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

            width: parent.width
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

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.look.u(24)
        spacing: root.look.u(6)

        Row {
            spacing: root.look.u(4)

            GreeterButton {
                look: root.look
                visible: root.sessionName !== ""
                enabled: root.sessionCount > 1
                icon: "windows"
                text: root.sessionName
                label: `${root.look.tr("session")}: ${root.sessionName}`
                onClicked: root.nextSession()
            }

            GreeterButton {
                look: root.look
                visible: root.layoutName !== ""
                icon: "keyboard"
                text: root.layoutName
                label: `${root.look.tr("layout")}: ${root.layoutName}`
                onClicked: root.nextLayout()
            }
        }

        Row {
            spacing: root.look.u(4)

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
                    label: root.look.tr(powerButton.modelData.action)
                    text: powerButton.lit ? powerButton.label : ""
                    onClicked: root.power(powerButton.modelData.action)
                }
            }
        }
    }
}
