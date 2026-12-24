import QtQuick
import QtTest
import "../../../modules/bar/barLogic.js" as Logic

TestCase {
    name: "BarLogic"

    function test_visibilityMode() {
        compare(Logic.visibilityMode(undefined), { mode: "always", error: "" });
        compare(Logic.visibilityMode("autohide"), { mode: "autohide", error: "" });
        compare(Logic.visibilityMode("hidden"), { mode: "hidden", error: "" });
        for (const bad of ["Always", "", 1, null, "auto"]) {
            const out = Logic.visibilityMode(bad);
            compare(out.mode, "always", `value ${bad}`);
            verify(out.error !== "", `error for ${bad}`);
        }
    }

    function test_shownThickness() {
        compare(Logic.shownThickness("always", false, 30, 3), 30);
        compare(Logic.shownThickness("hidden", true, 30, 3), 0);
        compare(Logic.shownThickness("autohide", false, 30, 3), 3);
        compare(Logic.shownThickness("autohide", true, 30, 3), 30);
    }

    function test_reservedThickness() {
        compare(Logic.reservedThickness("always", 38), 49);
        compare(Logic.reservedThickness("always", 38, 0), 38);
        compare(Logic.reservedThickness("always", 38, 15), 53);
        compare(Logic.reservedThickness("autohide", 38, 15), 0);
        compare([Logic.windowGap(undefined), Logic.windowGap(-3), Logic.windowGap(99), Logic.windowGap(7.4)], [11, 0, 60, 7]);
        compare(Logic.reservedThickness("autohide", 38), 0);
        compare(Logic.reservedThickness("hidden", 38), 0);
    }

    function test_place() {
        compare(Logic.place(500, 200, 0, 1000), 400);
        compare(Logic.place(50, 200, 20, 1000), 20);
        compare(Logic.place(990, 200, 0, 1000), 800);
        compare(Logic.place(100, 300, 0, 200), 0);
    }

    function test_cornerRadius() {
        compare(Logic.cornerRadius(38, 38, 30, 30, 16), 16);
        compare(Logic.cornerRadius(0, 38, 30, 30, 16), 0);
        compare(Logic.cornerRadius(38, 38, 0, 30, 16), 0);
        compare(Logic.cornerRadius(19, 38, 30, 30, 16), 8);
        compare(Logic.cornerRadius(3, 30, 30, 30, 16), 1.6);
        compare(Logic.cornerRadius(60, 30, 30, 30, 16), 16);
        compare(Logic.cornerRadius(10, 0, 30, 30, 16), 0);
    }

    function test_bulge() {
        const d = Logic.bulge(undefined, "full");
        compare([d.amplitude, d.half, d.on], [7, 72, true]);
        verify(Math.abs(d.lift - 2.1) < 1e-9 && Math.abs(d.zoom - 0.09) < 1e-9);
        compare(d.lensHalf, 108);
        const full = Logic.bulge({ swell: 100, lift: 100, zoom: 100, width: 200 }, "full");
        compare([full.amplitude, full.half, full.lift, full.zoom], [14, 144, 6, 0.3]);
        // Out of range and wrong types fall back to limits and defaults.
        compare(Logic.bulge({ swell: 500, width: 10, lift: "x" }, "full").amplitude, 14);
        compare(Logic.bulge({ width: 10 }, "full").half, 36);
        // Only the lens: the swelling is flat but the effect is on.
        const lensOnly = Logic.bulge({ swell: 0 }, "full");
        compare([lensOnly.amplitude, lensOnly.on], [0, true]);
        compare(Logic.bulge({ swell: 0, lift: 0, zoom: 0 }, "full").on, false);
        // Nothing moves below the full motion level.
        const reduced = Logic.bulge(undefined, "reduced");
        compare([reduced.amplitude, reduced.lift, reduced.zoom, reduced.on], [0, 0, 0, false]);
    }

    // A 1000x600 desktop hole with 20 px corners.
    readonly property var segs: Logic.perimeter({ x: 30, y: 40, width: 1000, height: 600 }, { tl: 20, tr: 20, br: 20, bl: 20 })

    function near(a, b) {
        return Math.abs(a - b) < 0.01;
    }

    function test_perimeter() {
        compare(segs.length, 8);
        verify(near(Logic.perimeterLength(segs), 2 * (960 + 560) + 2 * Math.PI * 20));
        const square = Logic.perimeter({ x: 0, y: 0, width: 100, height: 50 }, {});
        verify(near(Logic.perimeterLength(square), 300));
        // The end of each corner meets the next edge.
        const end = Logic.segmentPoint(segs[1], segs[1].len);
        verify(near(end.x, 1030) && near(end.y, 60));
    }

    function test_nearestOnPerimeter() {
        // Above the middle of the top edge, on the top bar.
        verify(near(Logic.nearestOnPerimeter(segs, 530, 10), 480));
        // On the right bar, level with the middle of the right edge.
        const s = Logic.nearestOnPerimeter(segs, 1045, 340);
        verify(near(s, 960 + Math.PI * 10 + 280));
        // In a corner of the frame: on the corner arc.
        const c = Logic.nearestOnPerimeter(segs, 1040, 30);
        verify(c > 960 && c < 960 + Math.PI * 10);
    }

    function test_holePoints() {
        const flat = Logic.holePoints(segs, 0, 0, 0);
        verify(flat.every(p => p.x >= 29.99 && p.x <= 1030.01 && p.y >= 39.99 && p.y <= 640.01));
        // A swelling in the middle of the top edge goes down into the desktop.
        const top = Logic.holePoints(segs, 480, 60, 10);
        const deepest = top.reduce((m, p) => p.y > 40 && Math.abs(p.x - 530) < 60 ? Math.max(m, p.y) : m, 40);
        verify(near(deepest, 50));
        // Past its half width the edge is flat again.
        verify(top.filter(p => Math.abs(p.x - 530) > 61 && p.x > 50 && p.x < 1010 && p.y < 100).every(p => near(p.y, 40)));
        // It wraps around the start of the perimeter and bends around corners.
        const wrapped = Logic.holePoints(segs, -5, 60, 10);
        verify(wrapped.some(p => p.x < 60 && p.y > 40 && p.y < 60 && p.x > 30));
        verify(wrapped.length > flat.length);
    }


    function test_lens() {
        const p = Logic.pointOnPerimeter(segs, 480);
        verify(near(p.x, 530) && near(p.y, 40));
        const wrapped = Logic.pointOnPerimeter(segs, Logic.perimeterLength(segs) + 480);
        verify(near(wrapped.x, 530));
        const rect = { x: 30, y: 40, width: 1000, height: 600 };
        compare(Logic.lensWeight("top", { x: 530, y: 40 }, rect, 60), 1);
        compare(Logic.lensWeight("left", { x: 530, y: 40 }, rect, 60), 0);
        // In the top-right corner both bars get part of it.
        const corner = Logic.pointOnPerimeter(segs, 960 + Math.PI * 5);
        verify(Logic.lensWeight("top", corner, rect, 60) > 0.8);
        verify(Logic.lensWeight("right", corner, rect, 60) > 0.6);
        compare(Logic.lensWeight("top", { x: 0, y: 0 }, rect, 0), 0);
    }

    // P5-004: a panel grows out of the hover swelling and may join a side bar.
    function test_panelGeometry() {
        const inner = { x: 40, y: 50, width: 920, height: 510 };
        const g = o => Logic.panelGeometry({ edge: "top", center: 500, fullAlong: 300, fullDepth: 200, inner: inner,
            margin: 16, snap: Logic.PANEL_SNAP, startAlong: 72, startDepth: 7, openness: o });
        // Closed: the swelling's size at the widget.
        compare(g(0), { x: 464, y: 50, width: 72, height: 7, snapLow: false, snapHigh: false });
        // Open: full size, centred.
        compare(g(1), { x: 350, y: 50, width: 300, height: 200, snapLow: false, snapHigh: false });
        // Near the right bar: it reaches it.
        const right = Logic.panelGeometry({ edge: "top", center: 900, fullAlong: 300, fullDepth: 200, inner: inner,
            margin: 16, snap: Logic.PANEL_SNAP, startAlong: 72, startDepth: 7, openness: 1 });
        verify(right.snapHigh && !right.snapLow);
        compare(right.x + right.width, 960);
        // Elastic overshoot never leaves the desktop area.
        const over = Logic.panelGeometry({ edge: "top", center: 900, fullAlong: 300, fullDepth: 200, inner: inner,
            margin: 16, snap: Logic.PANEL_SNAP, startAlong: 72, startDepth: 7, openness: 1.1 });
        compare(over.x + over.width, 960);
        verify(over.height > 200);
        // A bottom panel grows upward from the bottom edge.
        const bottom = Logic.panelGeometry({ edge: "bottom", center: 500, fullAlong: 300, fullDepth: 100, inner: inner,
            margin: 16, snap: Logic.PANEL_SNAP, startAlong: 72, startDepth: 7, openness: 1 });
        compare(bottom.y + bottom.height, 560);
        // A left panel: along y, depth along x.
        const left = Logic.panelGeometry({ edge: "left", center: 300, fullAlong: 100, fullDepth: 250, inner: inner,
            margin: 16, snap: Logic.PANEL_SNAP, startAlong: 72, startDepth: 7, openness: 1 });
        compare(left, { x: 40, y: 250, width: 250, height: 100, snapLow: false, snapHigh: false });
    }

    function test_panelTab() {
        const rect = { x: 40, y: 50, width: 920, height: 510 };
        const segs = Logic.perimeter(rect, { tl: 16, tr: 16, br: 16, bl: 16 });
        const top = Logic.panelTab(segs, "top", { x: 350, y: 50, width: 300, height: 200 }, false, true, 16, 16);
        compare(top.from, 350 - 56);
        compare(top.to, 650 - 56);
        compare(top.depth, 200);
        verify(!top.snapStart && top.snapEnd);
        // The bottom bar runs right to left: its low side is the end.
        const bottom = Logic.panelTab(segs, "bottom", { x: 350, y: 460, width: 300, height: 100 }, true, false, 16, 16);
        compare(bottom.depth, 100);
        verify(bottom.snapEnd && !bottom.snapStart);
        compare(Logic.panelTab(segs, "top", { x: 0, y: 0, width: 0, height: 0 }, false, false, 16, 16), null);
    }

    function test_tabInTheBorder() {
        const rect = { x: 40, y: 50, width: 920, height: 510 };
        const segs = Logic.perimeter(rect, { tl: 16, tr: 16, br: 16, bl: 16 });
        const tab = { edge: "top", from: 294, to: 594, depth: 200, farRadius: 16, baseRadius: 16 };
        const outline = Logic.tabOutline(segs, tab);
        // Starts and ends on the bar edge, reaches its depth.
        compare(outline.points[0].y, 50);
        compare(outline.points[outline.points.length - 1].y, 50);
        compare(Math.max(...outline.points.map(p => p.y)), 250);
        const points = Logic.holePoints(segs, 0, 0, 0, tab);
        verify(points.some(p => Math.abs(p.y - 250) < 0.001));
        // Nothing of the plain border is left under the tab.
        verify(!points.some(p => p.y === 50 && p.x > 350 && p.x < 650));
        // Joined to the right bar: the tab runs into the right edge, below the corner.
        const snapped = Logic.tabOutline(segs, { edge: "top", from: 594, to: 904, depth: 200, farRadius: 16, baseRadius: 16, snapEnd: true });
        const last = snapped.points[snapped.points.length - 1];
        compare(last.x, 960);
        compare(last.y, 266);
        // Joined to the left bar on the top edge: the range wraps past the start.
        const wrapped = Logic.tabOutline(segs, { edge: "top", from: 0, to: 300, depth: 200, farRadius: 16, baseRadius: 16, snapStart: true });
        verify(wrapped.from > wrapped.to);
        compare(wrapped.points[0].x, 40);
        const all = Logic.holePoints(segs, 0, 0, 0, { edge: "top", from: 0, to: 300, depth: 200, farRadius: 16, baseRadius: 16, snapStart: true });
        compare(all[0], wrapped.points[0]);
        verify(!all.some(p => p.x === 40 && p.y < 266));
        compare(Logic.tabOutline(segs, null), null);
    }

    function test_steppedTab() {
        const rect = { x: 40, y: 50, width: 920, height: 510 };
        const segs = Logic.perimeter(rect, { tl: 16, tr: 16, br: 16, bl: 16 });
        // Right bar (segment 2 runs down x = 960): a main part 200 deep from
        // y 100 to 500, and a part 500 deep from y 100 to 300.
        const seg = segs[2];
        const main = { x: 760, y: 100, width: 200, height: 400 };
        const ext = { x: 460, y: 100, width: 300, height: 200 };
        const pieces = Logic.tabPieces(seg, [main, ext]);
        compare(pieces.map(p => [Math.round(p.from), Math.round(p.to), Math.round(p.depth)]), [[34, 234, 500], [234, 434, 200]]);
        compare(Logic.tabPieces(seg, [main]), []);
        compare(Logic.tabPieces(seg, null), []);
        const tab = Logic.panelTab(segs, "right", { x: 460, y: 100, width: 500, height: 400 }, false, false, 16, 16, [main, ext]);
        compare(tab.pieces.length, 2);
        const outline = Logic.tabOutline(segs, tab);
        // Reaches both depths; past the step only its fillet (16 px).
        compare(Math.min(...outline.points.map(p => p.x)), 460);
        verify(outline.points.some(p => Math.abs(p.x - 760) < 0.001 && p.y > 300));
        verify(!outline.points.some(p => p.x < 760 - 0.001 && p.y > 300 + 16 + 0.001));
        // Without parts it is the plain tab.
        verify(Logic.panelTab(segs, "right", main, false, false, 16, 16).pieces === undefined);
    }
}
