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

    function test_columnsFor() {
        compare(Logic.columnsFor(0, 100, 10), 2);
        compare(Logic.columnsFor(200, 100, 10), 2);
        compare(Logic.columnsFor(420, 100, 10), 3);
        compare(Logic.columnsFor(430, 100, 10), 4);
        compare(Logic.columnsFor(440, 0, 10), 2);
    }

    function test_mainSize() {
        compare(Logic.mainSize({ width: 0, height: 0 }, { width: 2000, height: 1000 }), { width: 720, height: 640 });
        compare(Logic.mainSize({ width: 900, height: 700 }, { width: 2000, height: 1000 }), { width: 900, height: 700 });
        compare(Logic.mainSize({ width: 100, height: 100 }, { width: 2000, height: 1000 }), { width: 480, height: 360 });
        compare(Logic.mainSize({ width: 3000, height: 3000 }, { width: 1200, height: 800 }), { width: 1200, height: 800 });
        // A monitor smaller than the minimum wins.
        compare(Logic.mainSize(null, { width: 300, height: 200 }), { width: 300, height: 200 });
    }

    function test_panelLayout() {
        compare(Logic.panelLayout(720, 412, 12, 0, 2000, "left"), { width: 720, mainX: 0, subWidth: 412, subpanels: [] });
        // Bar on the right: subpanels to the left, newest further out.
        compare(Logic.panelLayout(720, 412, 12, 2, 2000, "left"), { width: 1568, mainX: 848, subWidth: 412, subpanels: [424, 0] });
        // Bar on the left: to the right.
        compare(Logic.panelLayout(720, 412, 12, 2, 2000, "right"), { width: 1568, mainX: 0, subWidth: 412, subpanels: [732, 1156] });
        // Room for one: the second covers the first.
        compare(Logic.panelLayout(720, 412, 12, 2, 1200, "left").subpanels, [56, 56]);
        // No room: over the main view's far side.
        compare(Logic.panelLayout(720, 412, 12, 1, 720, "left").subpanels, [0]);
        compare(Logic.panelLayout(720, 412, 12, 1, 720, "right").subpanels, [308]);
    }

    function test_normalizeTiles() {
        compare(Logic.normalizeTiles(undefined), Logic.defaultTiles());
        compare(Logic.normalizeTiles("x"), Logic.defaultTiles());
        // The open applications became part of the workspaces tile.
        compare(Logic.normalizeTiles([{ type: "openApps", w: 4, h: 1, options: { monitor: "all" } }]), [{ type: "workspaces", w: 4, h: 1 }]);
        compare(Logic.normalizeTiles([{ type: "workspaces", w: 2, h: 1 }, { type: "openApps", w: 2, h: 2 }]), [{ type: "workspaces", w: 2, h: 1 }]);
        compare(Logic.normalizeTiles([]), []);
        // Old size names are converted; sizes kept in their limits; unknown
        // and repeated types dropped.
        compare(Logic.normalizeTiles([{ type: "clock", size: "large" }, { type: "nope" }, { type: "clock", w: 1, h: 1 },
            { type: "calendar", size: "small" }, null, { type: "network", w: 9, h: 0 }, { type: "files" }]),
            [{ type: "clock", w: 2, h: 2 }, { type: "calendar", w: 2, h: 1 }, { type: "network", w: 2, h: 1 }, { type: "files", w: 2, h: 1 }]);
    }

    function test_sizeClass() {
        compare(Logic.sizeClass(1, 1), "small");
        compare(Logic.sizeClass(1, 3), "tall");
        compare(Logic.sizeClass(3, 1), "wide");
        compare(Logic.sizeClass(2, 2), "large");
    }

    function test_pack() {
        const r = Logic.pack([{ type: "calendar", w: 2, h: 2 }, { type: "clock", w: 2, h: 1 },
            { type: "weather", w: 1, h: 1 }, { type: "network", w: 1, h: 1 }, { type: "files", w: 3, h: 1 }], 4);
        compare(r.tiles.map(t => [t.type, t.col, t.row, t.w, t.h]), [
            ["calendar", 0, 0, 2, 2], ["clock", 2, 0, 2, 1], ["weather", 2, 1, 1, 1], ["network", 3, 1, 1, 1], ["files", 0, 2, 3, 1]]);
        compare(r.rows, 3);
        // A small tile fills the hole a wider one left.
        const h = Logic.pack([{ type: "clock", w: 1, h: 1 }, { type: "files", w: 2, h: 1 }, { type: "network", w: 1, h: 1 }], 3);
        compare(h.tiles.map(t => [t.col, t.row]), [[0, 0], [1, 0], [0, 1]]);
        compare(Logic.pack([], 4), { tiles: [], rows: 0 });
        // Never wider than the grid.
        compare(Logic.pack([{ type: "clock", w: 4, h: 1 }], 2).tiles[0].w, 2);
    }

    function test_editing() {
        const t = [{ type: "clock", w: 2, h: 1 }, { type: "weather", w: 2, h: 1 }, { type: "files", w: 2, h: 1 }];
        compare(Logic.moveTile(t, 0, 2).map(x => x.type), ["weather", "files", "clock"]);
        compare(Logic.moveTile(t, 2, -5).map(x => x.type), ["files", "clock", "weather"]);
        compare(Logic.moveTile(t, 7, 0), t);
        compare(t[0].type, "clock");
        // The closest size the type has: clock has 2×2, files has 2×2.
        compare(Logic.resizeTile(t, 0, 3, 2)[0], { type: "clock", w: 2, h: 2 });
        compare(Logic.resizeTile(t, 2, 1, 7)[2], { type: "files", w: 2, h: 2 });
        compare(Logic.removeTile(t, 1).map(x => x.type), ["clock", "files"]);
        compare(Logic.missingTypes(t), ["calendar", "performance", "network", "devices", "actions", "workspaces", "audio", "media", "bluetooth", "notifications", "timer", "updates", "clipboard", "favorites", "window", "launcher", "dnd", "keepAwake", "keyboard", "screenshot", "power", "tray", "palettes", "profile", "scale", "accessibility", "activity", "wellbeing", "cleanup",
            "toggles", "wifi", "bluetoothPower", "micMute", "gameMode", "brightness", "battery", "settings", "settingsApps"]);
        compare(Logic.addTile(t, "calendar")[3], { type: "calendar", w: 2, h: 2 });
        compare(Logic.addTile(t, "clock").length, 3);
        compare(Logic.addTile(t, "nope").length, 3);
        compare(Logic.sizesOf("calendar"), [{ w: 2, h: 2 }, { w: 2, h: 1 }]);
        compare(Logic.sizesOf("nope"), []);
    }

    function test_cellsFor() {
        compare(Logic.cellsFor(140, 140, 12), 1);
        compare(Logic.cellsFor(292, 140, 12), 2);
        compare(Logic.cellsFor(360, 140, 12), 2);
        compare(Logic.cellsFor(380, 140, 12), 3);
        compare(Logic.cellsFor(-50, 140, 12), 1);
    }

    function test_sizes() {
        compare(Logic.nearestSize("clock", 1, 1), { w: 1, h: 1 });
        compare(Logic.nearestSize("clock", 1, 3), { w: 1, h: 2 });
        compare(Logic.nearestSize("weather", 3, 1), { w: 2, h: 1 });
        compare(Logic.nearestSize("weather", 4, 1), { w: 4, h: 1 });
        compare(Logic.nearestSize("clock", NaN, 1), { w: 2, h: 1 });
        // Steps go to the closest size in that direction.
        compare(Logic.stepSize("clock", { w: 1, h: 1 }, 1, 0), { w: 2, h: 1 });
        compare(Logic.stepSize("clock", { w: 1, h: 1 }, 0, 1), { w: 1, h: 2 });
        compare(Logic.stepSize("clock", { w: 2, h: 2 }, 0, 1), { w: 2, h: 2 });
        compare(Logic.stepSize("weather", { w: 2, h: 1 }, 1, 0), { w: 4, h: 1 });
        compare(Logic.stepSize("network", { w: 2, h: 1 }, 0, 1), { w: 2, h: 1 });
    }

    function test_cardFilled() {
        compare(Logic.panelBackground("transparent"), "transparent");
        compare(Logic.panelBackground(undefined), "filled");
        compare(Logic.panelBackground("nope"), "filled");
        // "auto" (the default) follows the panel.
        verify(Logic.cardFilled({ type: "clock" }, undefined));
        verify(!Logic.cardFilled({ type: "clock" }, "transparent"));
        verify(!Logic.cardFilled({ type: "clock", options: { card: "auto" } }, "transparent"));
        // The tile's own choice wins.
        verify(Logic.cardFilled({ type: "clock", options: { card: "filled" } }, "transparent"));
        verify(!Logic.cardFilled({ type: "clock", options: { card: "transparent" } }, "filled"));
        compare(Logic.normalizeTiles([{ type: "clock", options: { card: "transparent" } }])[0].options, { card: "transparent" });
    }

    function test_header() {
        compare(Logic.greetingPeriod(0), "night");
        compare(Logic.greetingPeriod(4), "night");
        compare(Logic.greetingPeriod(5), "morning");
        compare(Logic.greetingPeriod(11), "morning");
        compare(Logic.greetingPeriod(12), "afternoon");
        compare(Logic.greetingPeriod(19), "afternoon");
        compare(Logic.greetingPeriod(20), "evening");
        compare(Logic.greetingPeriod(23), "evening");
        compare(Logic.greetingPeriod(NaN), "morning");
        compare(Logic.greetingPeriod(24), "morning");
    }

    function test_shapeSeed() {
        compare(Logic.shapeSeed("clock"), Logic.shapeSeed("clock"));
        verify(Logic.shapeSeed("clock") !== Logic.shapeSeed("weather"));
        for (const t of ["", "clock", "notifications", undefined]) {
            const s = Logic.shapeSeed(t);
            verify(s >= 0 && s < 1, `${t}: ${s}`);
        }
    }

    function test_options() {
        compare(Logic.optionsOf("audio").view[0], "dial");
        // Every type has the common card option, after its own.
        compare(Logic.optionsOf("network"), { card: ["auto", "filled", "transparent"] });
        compare(Object.keys(Logic.optionsOf("audio")), ["view", "card"]);
        compare(Logic.optionsOf("nope"), {});
        verify(Logic.isCommonOption("card"));
        verify(!Logic.isCommonOption("view"));
        compare(Logic.optionsOf("clock").seconds, ["off", "on"]);
        const t = Logic.normalizeTiles([{ type: "audio", w: 2, h: 2, options: { view: "wave", nope: 1 } }, { type: "network", options: { view: "wave" } }]);
        compare(t[0].options, { view: "wave" });
        verify(t[1].options === undefined);
        compare(Logic.normalizeTiles([{ type: "audio", options: { view: "nope" } }])[0].options, undefined);
        compare(Logic.optionValue(t[0], "view"), "wave");
        compare(Logic.optionValue({ type: "audio" }, "view"), "dial");
        compare(Logic.optionValue({ type: "network" }, "view"), "");
        compare(Logic.optionValue({ type: "clock" }, "view"), "digital");
        const changed = Logic.setTileOption(t, 0, "view", "ring");
        compare(changed[0].options.view, "ring");
        compare(t[0].options.view, "wave");
        compare(Logic.setTileOption(t, 0, "view", "nope"), t);
        compare(Logic.setTileOption(t, 1, "view", "ring")[1], t[1]);
        // Resizing keeps the options.
        compare(Logic.resizeTile(changed, 0, 1, 1)[0], { type: "audio", w: 1, h: 1, options: { view: "ring" } });
    }

    function test_normalizePages() {
        const def = Logic.normalizePages(undefined);
        compare(def.map(p => p.id), ["general", "control"]);
        compare(def[0].header, true);
        compare(def[1].header, false);
        compare(def[0].tiles, Logic.defaultTiles());
        compare(def[1].tiles[0], { type: "toggles", w: 4, h: 1 });
        compare(def[1].tiles[1], { type: "audio", w: 2, h: 2, options: { view: "sliders" } });
        // Only General saved (after the v3 migration): Control comes back.
        const only = Logic.normalizePages([{ id: "general", tiles: [{ type: "clock", w: 1, h: 1 }], header: false }]);
        compare(only.map(p => p.id), ["general", "control"]);
        compare(only[0].tiles, [{ type: "clock", w: 1, h: 1 }]);
        compare(only[0].header, false);
        // Own pages, bad ids, duplicates, long names, unknown icons.
        const mixed = Logic.normalizePages([{ id: "page-1", name: "  Música  ", icon: "music" }, { id: "Bad Id" },
            { id: "page-1" }, { id: "control", name: "x".repeat(60), icon: "nope", tiles: [] }]);
        compare(mixed.map(p => p.id), ["general", "page-1", "control"]);
        compare(mixed[1], { id: "page-1", name: "Música", icon: "music", header: false, tiles: [] });
        compare(mixed[2].name.length, 40);
        compare(mixed[2].icon, "");
        compare(mixed[2].tiles, []);
    }

    function test_pageIconAndTitle() {
        compare(Logic.pageIcon({ id: "general" }), "dashboard");
        compare(Logic.pageIcon({ id: "control" }), "settings");
        compare(Logic.pageIcon({ id: "page-1" }), "dashboard");
        compare(Logic.pageIcon({ id: "control", icon: "music" }), "music");
        compare(Logic.pageTitle({ id: "general" }), { text: "", key: "dashboard.general" });
        compare(Logic.pageTitle({ id: "control" }), { text: "", key: "control.title" });
        compare(Logic.pageTitle({ id: "page-2", name: " " }), { text: "", key: "dashboard.page.untitled" });
        compare(Logic.pageTitle({ id: "control", name: "Ajustes" }), { text: "Ajustes", key: "" });
    }

    function test_pageEditing() {
        let r = Logic.addPage(undefined, "Juegos", "gamepad");
        compare(r.id, "page-1");
        compare(r.pages.map(p => p.id), ["general", "control", "page-1"]);
        compare(r.pages[2].icon, "gamepad");
        r = Logic.addPage(r.pages, "", "");
        compare(r.id, "page-2");
        let pages = Logic.removePage(r.pages, "page-1");
        compare(pages.map(p => p.id), ["general", "control", "page-2"]);
        compare(Logic.removePage(pages, "general").length, 3);
        compare(Logic.removePage(pages, "control").length, 3);
        pages = Logic.updatePage(pages, "control", { name: "Ajustes", icon: "gamepad", header: true });
        compare(pages[1].name, "Ajustes");
        compare(pages[1].header, true);
        pages = Logic.updatePage(pages, "page-2", { tiles: [{ type: "dnd", w: 1, h: 1 }] });
        compare(pages[2].tiles, [{ type: "dnd", w: 1, h: 1 }]);
        pages = Logic.movePage(pages, 2, 0);
        compare(pages.map(p => p.id), ["page-2", "general", "control"]);
        compare(Logic.movePage(pages, 0, 9).map(p => p.id), ["page-2", "general", "control"]);
        let many = undefined;
        for (let i = 0; i < 20; i++)
            many = Logic.addPage(many, "", "").pages;
        compare(many.length, 12);
        compare(Logic.addPage(many, "", "").id, "");
    }

    function test_activityChoices() {
        compare(Logic.activityChoices([], "", 4), [""]);
        compare(Logic.activityChoices(["A", "B", "", 3], "", 4), ["", "A", "B"]);
        compare(Logic.activityChoices(["A", "B", "C", "D", "E"], "", 4), ["", "A", "B", "C"]);
        compare(Logic.activityChoices(["A", "B", "C", "D", "E"], "E", 4), ["", "A", "B", "E"]);
        compare(Logic.activityChoices(["A", "B"], "Z", 4), ["", "A", "B"]);
        compare(Logic.activityChoices(null, "", 0), [""]);
    }
}
