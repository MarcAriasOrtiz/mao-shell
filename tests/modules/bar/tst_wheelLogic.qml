import QtQuick
import QtTest
import "../../../modules/bar/widgets/wheelLogic.js" as Logic

TestCase {
    name: "WheelLogic"

    function test_notches() {
        compare(Logic.notches(0, 120), { steps: 1, rest: 0 });
        compare(Logic.notches(0, -240), { steps: -2, rest: 0 });
        // A touchpad's small deltas add up.
        compare(Logic.notches(0, 50), { steps: 0, rest: 50 });
        compare(Logic.notches(50, 50), { steps: 0, rest: 100 });
        compare(Logic.notches(100, 50), { steps: 1, rest: 30 });
        compare(Logic.notches(30, -60), { steps: 0, rest: -30 });
        compare(Logic.notches(NaN, undefined), { steps: 0, rest: 0 });
    }

    function test_delta() {
        compare(Logic.delta(0, 120), 120);
        compare(Logic.delta(0, -120), -120);
        compare(Logic.delta(-120, 10), 120);
        compare(Logic.delta(120, 0), -120);
    }
}
