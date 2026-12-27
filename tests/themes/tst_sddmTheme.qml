import QtQuick
import QtTest
import "../../themes/sddm/mao-shell"
import "../../themes/sddm/mao-shell/greeterLogic.js" as Logic

// The login screen with stand-ins for the objects SDDM gives it.
Item {
    id: root

    width: 1720
    height: 720

    property var config: ({ language: "es", motion: "false", background: "/nope.jpg", surface: "red; }", opacity: "7" })
    property bool primaryScreen: true

    property var sddm: QtObject {
        property bool canSuspend: true
        property bool canReboot: true
        property bool canPowerOff: false
        property var calls: []

        signal loginFailed()
        signal loginSucceeded()
        signal informationMessage(string message)

        function login(user, password, session) {
            calls.push(["login", user, password, session]);
        }
        function suspend() {
            calls.push(["suspend"]);
        }
        function reboot() {
            calls.push(["reboot"]);
        }
    }

    property var userModel: ListModel {
        property int lastIndex: 0
        property string lastUser: "ana"

        ListElement { name: "ana"; realName: "Ana"; needsPassword: true }
        ListElement { name: "leo"; realName: ""; needsPassword: true }
    }

    property var sessionModel: ListModel {
        property int lastIndex: 1

        ListElement { name: "Plasma" }
        ListElement { name: "Hyprland" }
    }

    property var keyboard: QtObject {
        property bool capsLock: false
        property int currentLayout: 0
        property var layouts: [{ shortName: "es" }]
    }

    Main {
        id: theme

        anchors.fill: parent
    }

    function find(item, test) {
        if (test(item))
            return item;
        for (const child of item.children) {
            const found = root.find(child, test);
            if (found)
                return found;
        }
        return null;
    }

    TestCase {
        name: "SddmTheme"
        when: windowShown

        function init() {
            root.sddm.calls = [];
        }

        function button(label) {
            return root.find(theme, i => i instanceof GreeterButton && i.label === label && i.visible);
        }

        function type(text) {
            for (const c of text)
                keyClick(c);
        }

        function test_1_login() {
            // Nothing typed: not tried, as it would count as a failure.
            keyClick(Qt.Key_Return);
            compare(root.sddm.calls, []);
            type("abc");
            keyClick(Qt.Key_Return);
            compare(root.sddm.calls, [["login", "ana", "abc", 1]]);
            verify(theme.busy);
            root.sddm.loginFailed();
            compare(theme.message, "Contraseña incorrecta");
            verify(!theme.busy);
            // The field is ready again, and empty.
            type("d");
            keyClick(Qt.Key_Escape);
            type("ef");
            keyClick(Qt.Key_Return);
            compare(root.sddm.calls[1], ["login", "ana", "ef", 1]);
            root.sddm.informationMessage("Locked\u0007 account");
            compare(theme.message, "Locked account");
            root.sddm.loginFailed();
        }

        function test_2_choices() {
            // Only an icon: its name shows above, and follows each click.
            const session = root.find(theme, i => i.objectName === "session");
            const panel = root.find(theme, i => i instanceof LoginPanel);
            compare(session.text, "");
            mouseMove(session, 5, 5);
            tryCompare(panel, "named", "Sesión: Hyprland");
            // Before any click: after one, QtTest no longer moves the hover.
            mouseMove(theme, 300, 300);
            tryCompare(panel, "named", "");
            mouseClick(session);
            compare(theme.sessionIndex, 0);
            compare(panel.named, "Sesión: Plasma");
            mouseClick(button("Usuario: Ana"));
            verify(button("Usuario: leo") !== null);
            mouseClick(button("Suspender"));
            compare(root.sddm.calls, [["suspend"]]);
            // What the system cannot do is not offered.
            compare(button("Apagar"), null);
        }

        function test_3_logic() {
            compare(Logic.colour("red; }", "#000000"), "#000000");
            compare(Logic.number("7", 0.5, 1, 0.7), 1);
            compare(Logic.number("", 0.5, 1, 0.7), 0.7);
            compare(Logic.fileUrl("http://x/y.png"), "");
            compare(Logic.fileUrl("/a b/c#1.png"), "file:///a%20b/c%231.png");
            compare(Logic.language("", "fr_FR"), "en");
            compare(Object.keys(Logic.TEXTS.es), Object.keys(Logic.TEXTS.en));
        }

        function test_4_leaves() {
            root.sddm.loginSucceeded();
            compare(theme.shown, 0);
        }
    }
}
