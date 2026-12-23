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

    function test_bounds() {
        // No other widgets: the whole bar.
        compare(Wave.bounds(0, 1000, 400, 600, []), { left: 0, right: 1000, gapLeft: 400, gapRight: 600 });
        // Up to the nearest widget on each side of the player.
        compare(Wave.bounds(0, 1000, 400, 600, [{ a: 20, b: 80 }, { a: 100, b: 150 }, { a: 800, b: 900 }]),
            { left: 150, right: 800, gapLeft: 400, gapRight: 600 });
        // Without a player: a widget on the middle takes its place.
        compare(Wave.bounds(0, 1000, NaN, NaN, [{ a: 450, b: 550 }, { a: 900, b: 950 }]),
            { left: 0, right: 900, gapLeft: 450, gapRight: 550 });
        compare(Wave.bounds(0, 1000, NaN, NaN, [{ a: 100, b: 200 }]), { left: 200, right: 1000, gapLeft: 500, gapRight: 500 });
        // Empty or broken spans are ignored.
        compare(Wave.bounds(0, 1000, 400, 600, [{ a: 50, b: 50 }, null, { a: NaN, b: 3 }]).left, 0);
    }

    function test_sideSpan() {
        const panel = [{ x: 40, y: 600, width: 300, height: 400 }];
        // Down to the border at 1000: from the bar to its far side and curve.
        compare(Wave.sideSpan(panel, "left", 40, 1880, 1000, 32, 20, 800, 1000), { a: 40, b: 360 });
        compare(Wave.sideSpan([{ x: 1580, y: 600, width: 300, height: 380 }], "right", 40, 1880, 1000, 32, 20, 800, 1000), { a: 1560, b: 1880 });
        // Above the wave, on another bar or closed: nothing.
        compare(Wave.sideSpan([{ x: 40, y: 500, width: 300, height: 400 }], "left", 40, 1880, 1000, 32, 20, 800, 1000), null);
        compare(Wave.sideSpan(panel, "top", 40, 1880, 1000, 32, 20, 800, 1000), null);
        compare(Wave.sideSpan([{ x: 0, y: 0, width: 0, height: 0 }], "left", 40, 1880, 1000, 32, 20, 800, 1000), null);
        // Only the part of a stepped panel that comes down counts.
        compare(Wave.sideSpan(panel.concat([{ x: 340, y: 600, width: 200, height: 100 }]), "left", 40, 1880, 1000, 32, 20, 800, 1000).b, 360);
        // Never past the player, or the middle without one.
        compare(Wave.sideSpan([{ x: 40, y: 600, width: 900, height: 400 }], "left", 40, 1880, 1000, 32, 20, 800, 1000).b, 800);
        compare(Wave.sideSpan([{ x: 40, y: 600, width: 1500, height: 400 }], "left", 40, 1880, 1000, 32, 20, NaN, NaN).b, 960);
    }

    function test_overlapped() {
        const now = [{ a: 10, b: 300, toward: "b" }, { a: 700, b: 900, toward: "a" }];
        const before = [{ a: 10, b: 300, toward: "b" }, { a: 700, b: 950, toward: "a" }];
        // Still: both the same.
        compare(Wave.overlapped([now]), { wave: now, cut: now });
        // Moving: the wave over both, the border lowered where both agree.
        compare(Wave.overlapped([now, before]), { wave: before, cut: now });
        compare(Wave.overlapped([before, now]), { wave: before, cut: now });
        // Appearing or going away: drawn, and not lowered yet.
        compare(Wave.overlapped([[], now]), { wave: now, cut: [] });
        compare(Wave.overlapped([[]]), { wave: [], cut: [] });
        compare(Wave.overlapped(null), { wave: [], cut: [] });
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

    function test_dipShare() {
        compare(Wave.dipShare(60), 0.6);
        compare(Wave.dipShare(0), 0);
        compare(Wave.dipShare(200), 0.9);
        compare(Wave.dipShare(-5), 0);
        compare(Wave.dipShare(undefined), Wave.DIP);
        compare(Wave.dipShare("x"), Wave.DIP);
    }

    function test_dip() {
        const pts = [{ x: 0, y: 0 }, { x: 100, y: 0 }, { x: 100, y: 50 }, { x: 0, y: 50 }];
        // Bottom border y 50, from x 100 to 0: lowered between 20 and 60, with steps.
        compare(Wave.dip(pts, 50, [{ a: 20, b: 60 }], 10), [{ x: 0, y: 0 }, { x: 100, y: 0 }, { x: 100, y: 50 },
            { x: 60, y: 50 }, { x: 60, y: 60 }, { x: 20, y: 60 }, { x: 20, y: 50 }, { x: 0, y: 50 }]);
        compare(Wave.dip(pts, 50, [], 10), pts);
        compare(Wave.dip(pts, 50, [{ a: 20, b: 60 }], 0), pts);
    }

    function test_phase() {
        compare(Wave.phase(0, 0, 310, 32, 100), 0);
        fuzzyCompare(Wave.phase(1, 0, 310, 32, 100), 0.1, 1e-9);
        fuzzyCompare(Wave.phase(15, 0, 310, 32, 100), 0.5, 1e-9);
        compare(Wave.phase(NaN, 0, 310, 32, 100), 0);
        compare(Wave.phase(1, 10, 10, 32, 100), 0);
    }
}
