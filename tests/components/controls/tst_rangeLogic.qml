import QtQuick
import QtTest
import "../../../components/controls/rangeLogic.js" as Logic

TestCase {
    name: "RangeLogic"

    readonly property var keys: ({ up: [1, 2], down: [3, 4], pageUp: 5, pageDown: 6, home: 7, end: 8 })

    function test_clampAndSnap() {
        compare(Logic.clamp(-1), 0);
        compare(Logic.clamp(2), 1);
        compare(Logic.clamp(NaN), 0);
        compare(Logic.clamp(undefined), 0);
        compare(Logic.snap(0.32, 0.05), 0.3);
        compare(Logic.snap(0.999, 0.01), 1);
        compare(Logic.snap(0.123, 0), 0.123);
    }

    function test_fromPosition() {
        compare(Logic.fromPosition(50, 200), 0.25);
        compare(Logic.fromPosition(-5, 200), 0);
        compare(Logic.fromPosition(500, 200), 1);
        compare(Logic.fromPosition(5, 0), 0);
    }

    function test_fromAngle() {
        fuzzyCompare(Logic.fromAngle(0, -10, -1), 0.5, 0.001);
        fuzzyCompare(Logic.fromAngle(-10, 0, -1), 1 / 6, 0.001);
        fuzzyCompare(Logic.fromAngle(10, 0, -1), 5 / 6, 0.001);
        fuzzyCompare(Logic.fromAngle(-10, 10, -1), 0, 0.001);
        compare(Logic.fromAngle(-1, 10, -1), 0);
        compare(Logic.fromAngle(1, 10, -1), 1);
        compare(Logic.fromAngle(0, 0, 0.4), 0.4);
    }

    function test_dragDoesNotCrossTheGap() {
        compare(Logic.fromAngle(1, 10, 0.02), 0);
        compare(Logic.fromAngle(-1, 10, 0.98), 1);
    }

    function test_fromKey() {
        compare(Logic.fromKey(1, keys, 0.5, 0.05), 0.55);
        compare(Logic.fromKey(4, keys, 0.5, 0.05), 0.45);
        compare(Logic.fromKey(5, keys, 0.9, 0.05), 1);
        compare(Logic.fromKey(6, keys, 0.1, 0.05), 0);
        compare(Logic.fromKey(7, keys, 0.5, 0.05), 0);
        compare(Logic.fromKey(8, keys, 0.5, 0.05), 1);
        compare(Logic.fromKey(99, keys, 0.5, 0.05), -1);
    }

    function test_percent() {
        compare(Logic.percent(0.456), "46 %");
        compare(Logic.percent(7), "100 %");
    }

    function test_wheelNotches() {
        compare(Logic.wheelNotches(0, 120, 0), { steps: 1, rest: 0 });
        compare(Logic.wheelNotches(0, -240, 0), { steps: -2, rest: 0 });
        // Horizontal wheels: right raises.
        compare(Logic.wheelNotches(120, 0, 0), { steps: 1, rest: 0 });
        // A touchpad's small movements add up.
        compare(Logic.wheelNotches(0, 60, 0), { steps: 0, rest: 60 });
        compare(Logic.wheelNotches(0, 60, 60), { steps: 1, rest: 0 });
        compare(Logic.wheelNotches(NaN, undefined, 0), { steps: 0, rest: 0 });
    }
}
