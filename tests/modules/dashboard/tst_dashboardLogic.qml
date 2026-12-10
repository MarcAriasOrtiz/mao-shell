import QtQuick
import QtTest
import "../../../modules/dashboard/dashboardLogic.js" as Logic

TestCase {
    name: "DashboardLogic"

    function test_quickActions() {
        compare(Logic.quickActions({}), []);
        compare(Logic.quickActions(null), []);
        compare(Logic.quickActions({ doNotDisturb: true }), [{ name: "doNotDisturb", icon: "bell-off" }]);
        compare(Logic.quickActions({ lock: true, screenshot: true, doNotDisturb: true, editBars: true, settings: true }).map(a => a.name),
            ["lock", "screenshot", "doNotDisturb", "editBars", "settings"]);
        compare(Logic.quickActions({ settings: true, lock: false }).map(a => a.name), ["settings"]);
    }

    function test_connectedDevices() {
        const list = [
            { name: "A", connected: true }, { name: "B", connected: false }, { name: "C", connected: true },
            { name: "D", connected: true }, { name: "E", connected: true }, null
        ];
        const r = Logic.connectedDevices(list, 3);
        compare(r.shown.map(d => d.name), ["A", "C", "D"]);
        compare(r.more, 1);
        compare(Logic.connectedDevices(undefined, 3), { shown: [], more: 0 });
    }

    function test_address() {
        compare(Logic.address({ ipv4: "192.168.1.10", ipv6: "fe80::1" }), "192.168.1.10");
        compare(Logic.address({ ipv4: null, ipv6: "fe80::1" }), "fe80::1");
        compare(Logic.address(null), "");
    }

    function test_normalizeTiles() {
        compare(Logic.normalizeTiles(undefined), Logic.defaultTiles());
        compare(Logic.normalizeTiles("x"), Logic.defaultTiles());
        compare(Logic.normalizeTiles([]), []);
        compare(Logic.normalizeTiles([{ type: "clock", size: "large" }, { type: "nope" }, { type: "clock", size: "small" },
            { type: "calendar", size: "small" }, null, { type: "network" }]),
            [{ type: "clock", size: "large" }, { type: "calendar", size: "large" }, { type: "network", size: "wide" }]);
    }

    function test_columnsFor() {
        compare(Logic.columnsFor(0, 100, 10), 2);
        compare(Logic.columnsFor(200, 100, 10), 2);
        compare(Logic.columnsFor(420, 100, 10), 3);
        compare(Logic.columnsFor(430, 100, 10), 4);
        compare(Logic.columnsFor(440, 0, 10), 2);
    }

    function test_pack() {
        const r = Logic.pack([{ type: "calendar", size: "large" }, { type: "clock", size: "wide" },
            { type: "weather", size: "small" }, { type: "network", size: "small" }, { type: "files", size: "wide" }], 4);
        compare(r.tiles.map(t => [t.type, t.col, t.row, t.w, t.h]), [
            ["calendar", 0, 0, 2, 2], ["clock", 2, 0, 2, 1], ["weather", 2, 1, 1, 1], ["network", 3, 1, 1, 1], ["files", 0, 2, 2, 1]]);
        compare(r.rows, 3);
        // A small tile fills the hole a wide one left.
        const h = Logic.pack([{ type: "clock", size: "small" }, { type: "files", size: "wide" }, { type: "network", size: "small" }], 3);
        compare(h.tiles.map(t => [t.col, t.row]), [[0, 0], [1, 0], [0, 1]]);
        compare(Logic.pack([], 4), { tiles: [], rows: 0 });
        // Never wider than the grid.
        compare(Logic.pack([{ type: "clock", size: "wide" }], 1).tiles[0].w, 1);
    }

    function test_editing() {
        const t = [{ type: "clock", size: "wide" }, { type: "weather", size: "wide" }, { type: "files", size: "wide" }];
        compare(Logic.moveTile(t, 0, 2).map(x => x.type), ["weather", "files", "clock"]);
        compare(Logic.moveTile(t, 2, -5).map(x => x.type), ["files", "clock", "weather"]);
        compare(Logic.moveTile(t, 7, 0), t);
        compare(t[0].type, "clock");
        compare(Logic.nextSize({ type: "clock", size: "wide" }), "small");
        compare(Logic.nextSize({ type: "clock", size: "large" }), "wide");
        compare(Logic.nextSize({ type: "network", size: "small" }), "wide");
        compare(Logic.setSize(t, 2, "large")[2].size, "large");
        compare(Logic.setSize(t, 2, "small")[2].size, "wide");
        compare(Logic.removeTile(t, 1).map(x => x.type), ["clock", "files"]);
        compare(Logic.missingTypes(t), ["calendar", "performance", "network", "devices", "actions", "workspaces"]);
        compare(Logic.addTile(t, "calendar")[3], { type: "calendar", size: "large" });
        compare(Logic.addTile(t, "clock").length, 3);
        compare(Logic.addTile(t, "nope").length, 3);
    }
}
