import QtQuick
import QtTest
import "../../../modules/bar/waveLogic.js" as Wave

// The bottom bar's audio wave (P5-011).
TestCase {
    name: "WaveLogic"

    function test_regions() {
        compare(Wave.regions(0, 1000, 400, 600, "both", 10), [{ a: 10, b: 390, toward: "b" }, { a: 610, b: 990, toward: "a" }]);
        compare(Wave.regions(0, 1000, 400, 600, "left", 10).length, 1);
        compare(Wave.regions(0, 1000, 400, 600, "right", 10)[0].a, 610);
        // Without a player: the middle of the bar.
        compare(Wave.regions(0, 1000, NaN, NaN, "both", 0), [{ a: 0, b: 500, toward: "b" }, { a: 500, b: 1000, toward: "a" }]);
        compare(Wave.regions(0, 0, 0, 0, "both", 0), []);
    }

    function test_liftAt() {
        const regs = [{ a: 0, b: 100, toward: "a" }];
        const values = [1, 1, 1];
        compare(Wave.liftAt(0, regs, values, 20), 0);
        fuzzyCompare(Wave.liftAt(50, regs, values, 20), 20, 0.001);
        compare(Wave.liftAt(150, regs, values, 20), 0);
        // The lowest bars next to the player.
        const low = [1, 0, 0, 0, 0];
        verify(Wave.liftAt(10, regs, low, 20) > Wave.liftAt(90, regs, low, 20));
        verify(Wave.liftAt(90, [{ a: 0, b: 100, toward: "b" }], low, 20) > Wave.liftAt(10, [{ a: 0, b: 100, toward: "b" }], low, 20));
    }

    function test_sample() {
        compare(Wave.sample([], 0.5), 0);
        compare(Wave.sample([0.3], 0.9), 0.3);
        compare(Wave.sample([0, 1], 1), 1);
        verify(Wave.sample([1, 0, 1], 0.5) >= 0);
    }
}
