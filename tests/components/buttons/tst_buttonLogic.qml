import QtQuick
import QtTest
import "../../../components/buttons/buttonLogic.js" as Logic

TestCase {
    name: "ButtonLogic"

    readonly property var keys: ({ enter: Qt.Key_Enter, ret: Qt.Key_Return, space: Qt.Key_Space })

    function test_visualStatePriority() {
        compare(Logic.visualState(true, false, false, false), "idle");
        compare(Logic.visualState(true, false, false, true), "hovered");
        compare(Logic.visualState(true, false, true, true), "pressed");
        compare(Logic.visualState(true, true, true, true), "busy");
        compare(Logic.visualState(false, true, true, true), "disabled");
    }

    function test_activationKeys() {
        verify(Logic.isActivationKey(Qt.Key_Return, keys));
        verify(Logic.isActivationKey(Qt.Key_Enter, keys));
        verify(Logic.isActivationKey(Qt.Key_Space, keys));
        verify(!Logic.isActivationKey(Qt.Key_Escape, keys));
        verify(!Logic.isActivationKey(Qt.Key_A, keys));
    }

    function test_canActivate() {
        verify(Logic.canActivate(true, false));
        verify(!Logic.canActivate(false, false));
        verify(!Logic.canActivate(true, true));
    }
}
