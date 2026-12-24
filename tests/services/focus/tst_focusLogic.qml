import QtQuick
import QtTest
import "../../../services/focus/focusLogic.js" as Logic

TestCase {
    name: "FocusLogic"

    function test_moveAfterPointerKeepsState() {
        compare(Logic.shownAfterFocusMove(1100, 1000, 400, false), false);
        compare(Logic.shownAfterFocusMove(1400, 1000, 400, true), true);
    }

    function test_laterMoveShowsFocus() {
        compare(Logic.shownAfterFocusMove(1401, 1000, 400, false), true);
        compare(Logic.shownAfterFocusMove(5000, 0, 400, false), true);
    }

    function test_badInput() {
        compare(Logic.shownAfterFocusMove(NaN, 0, 400, false), true);
        compare(Logic.shownAfterFocusMove(10, 0, -5, false), true);
        compare(Logic.shownAfterFocusMove(0, 0, 400, undefined), false);
    }
}
