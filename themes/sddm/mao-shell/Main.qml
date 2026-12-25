// SDDM gives the theme its objects as context properties (config, sddm,
// userModel, sessionModel, keyboard, primaryScreen). Only this file uses them.
// qmllint disable unqualified
import QtQuick
import "greeterLogic.js" as Logic

// mao-shell's login screen (COMPONENT_SPECS.md §30.4): the desktop's frame,
// around the wallpaper (an image or a video), with the clock and the login over
// it at the left and the session and power actions at the bottom right. It opens and leaves as the bars do. Every monitor has one; the
// login is on the primary one.
Item {
    id: root

    width: 1920
    height: 1080

    // The checked values of theme.conf and theme.conf.user.
    QtObject {
        id: values

        readonly property string language: Logic.language(config.language, Qt.locale().name)
        readonly property var locale: Qt.locale(values.language === "es" ? "es_ES" : "en_GB")
        readonly property color surface: Logic.colour(config.surface, "#16161C")
        readonly property color surfaceHovered: Logic.colour(config.surfaceHovered, "#2B2B33")
        readonly property color text: Logic.colour(config.text, "#E6E6EC")
        readonly property color textMuted: Logic.colour(config.textMuted, "#A9A9B4")
        readonly property color primary: Logic.colour(config.primary, "#8AB4F8")
        readonly property color border: Logic.colour(config.border, "#3A3A44")
        readonly property color error: Logic.colour(config.error, "#F28B82")
        readonly property string background: Logic.fileUrl(config.background)
        readonly property string video: Logic.fileUrl(config.video)
        readonly property real opacity: Logic.number(config.opacity, 0.5, 1, 0.72)
        readonly property bool blur: Logic.flag(config.blur, true)
        readonly property bool motion: Logic.flag(config.motion, true)
        readonly property string font: config.font || "sans-serif"
        readonly property string fontMono: config.fontMono || "monospace"
        readonly property real scale: Logic.number(config.scale, 0.75, 2, 1) * Math.max(0.6, root.height / 1080)

        function u(size: real): real {
            return Math.round(size * values.scale);
        }

        function tr(key: string): string {
            return Logic.TEXTS[values.language][key] ?? key;
        }
    }

    readonly property bool primary: typeof primaryScreen === "undefined" || primaryScreen
    property int userIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    property bool busy: false
    property string message: ""

    // 0: no frame, the whole wallpaper. 1: the frame and the login.
    property real shown: 0

    Behavior on shown {
        NumberAnimation {
            duration: values.motion ? 650 : 0
            easing.type: Easing.OutCubic
        }
    }

    // The names in the models, by index.
    Instantiator {
        id: users

        model: userModel

        QtObject {
            required property string name
            required property string realName
            required property bool needsPassword
        }
    }

    Instantiator {
        id: sessions

        model: sessionModel

        QtObject {
            required property string name
        }
    }

    readonly property var user: users.count > root.userIndex ? users.objectAt(root.userIndex) : null
    readonly property var session: sessions.count > root.sessionIndex ? sessions.objectAt(root.sessionIndex) : null

    Backdrop {
        readonly property real rim: values.u(14) * root.shown

        anchors.fill: parent
        look: values
        radius: values.u(20) * root.shown
        hole: Qt.rect(rim, rim, root.width - 2 * rim, root.height - 2 * rim)
        shade: root.primary ? root.shown : 0
    }

    LoginPanel {
        id: panel

        x: -(1 - root.shown) * values.u(60)
        width: root.width
        height: root.height
        visible: root.primary
        focus: root.primary
        opacity: root.shown
        look: values

        userName: root.user?.name ?? userModel.lastUser ?? ""
        userTitle: Logic.label(root.user?.realName || root.user?.name || userModel.lastUser)
        userCount: users.count
        sessionName: Logic.label(root.session?.name)
        sessionCount: sessions.count
        layoutName: (keyboard.layouts?.length ?? 0) > 1 ? String(keyboard.layouts[keyboard.currentLayout]?.shortName ?? "").toUpperCase() : ""
        capsLock: keyboard.capsLock
        canSuspend: sddm.canSuspend
        canReboot: sddm.canReboot
        canPowerOff: sddm.canPowerOff
        busy: root.busy
        message: root.message

        onLogin: password => {
            // An empty try would count as a failure for faillock.
            if (password === "" && (root.user?.needsPassword ?? true))
                return;
            root.message = "";
            root.busy = true;
            sddm.login(panel.userName, password, root.sessionIndex);
        }
        onNextUser: root.userIndex = Logic.next(root.userIndex, users.count)
        onNextSession: root.sessionIndex = Logic.next(root.sessionIndex, sessions.count)
        onNextLayout: keyboard.currentLayout = Logic.next(keyboard.currentLayout, keyboard.layouts.length)
        onPower: action => {
            if (action === "suspend")
                sddm.suspend();
            else if (action === "reboot")
                sddm.reboot();
            else
                sddm.powerOff();
        }
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.busy = false;
            root.message = values.tr("wrong");
            panel.refuse();
        }

        // The frame leaves; the desktop starts with the same wallpaper.
        function onLoginSucceeded() {
            root.shown = 0;
        }

        // PAM's own words, for example a locked account.
        function onInformationMessage(message: string) {
            root.message = Logic.label(message).slice(0, 300);
        }
    }

    Component.onCompleted: {
        root.shown = 1;
        panel.forceActiveFocus();
    }
}
