import QtQuick
import QtTest
import "../../../services/session/sessionLogic.js" as Logic

TestCase {
    name: "SessionLogic"

    function test_actions() {
        compare(Logic.NAMES.filter(n => !Logic.ACTIONS[n].confirm), ["suspend"]);
        verify(Logic.isAction("reboot"));
        verify(!Logic.isAction("constructor"));
        compare(Logic.actionCommand("shutdown").slice(-3), ["PowerOff", "b", "true"]);
        compare(Logic.canCommand("suspend").slice(-1), ["CanSuspend"]);
    }

    function test_parseCan() {
        for (const yes of ["s \"yes\"\n", "s \"challenge\"", "s \"inhibited\""])
            verify(Logic.parseCan(yes));
        for (const no of ["s \"no\"", "s \"na\"", "", "yes", undefined])
            verify(!Logic.parseCan(no));
    }

    function test_errorKey() {
        compare(Logic.errorKey("failed", "Call failed: Operation inhibited by \"x\""), "session.error.inhibited");
        compare(Logic.errorKey("failed", "Interactive authentication required."), "session.error.denied");
        compare(Logic.errorKey("failed", "Access denied"), "session.error.denied");
        compare(Logic.errorKey("timeout", ""), "session.error.timeout");
        compare(Logic.errorKey("failed", "x"), "session.error.failed");
    }
}
