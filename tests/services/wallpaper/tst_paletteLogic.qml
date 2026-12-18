import QtQuick
import QtTest
import "../../../services/wallpaper/paletteLogic.js" as Logic

TestCase {
    name: "PaletteLogic"

    function makePalette(accent) {
        const p = { background: "#101010", foreground: "#F0F0F0" };
        for (let i = 0; i < 16; i++)
            p[`color${i}`] = accent ?? "#3060C0";
        return p;
    }

    function test_ids_and_names() {
        verify(Logic.isCustomId("custom-1"));
        verify(Logic.isCustomId("custom-42"));
        verify(!Logic.isCustomId("custom-0"));
        verify(!Logic.isCustomId("custom-x"));
        verify(!Logic.isCustomId("soft"));
        verify(!Logic.isCustomId(3));
        compare(Logic.cleanName("  Night  "), "Night");
        compare(Logic.cleanName(""), "");
        compare(Logic.cleanName("   "), "");
        compare(Logic.cleanName("a\nb"), "");
        compare(Logic.cleanName("x".repeat(41)), "");
        compare(Logic.cleanName(5), "");
    }

    function test_customList() {
        const good = Object.assign({ id: "custom-1", name: "Mine" }, makePalette());
        const r = Logic.customList([good, good, { id: "custom-2", name: "Bad", background: "red" },
            Object.assign({ id: "nope", name: "X" }, makePalette()), null, "x"]);
        compare(r.palettes.length, 1);
        compare(r.palettes[0].name, "Mine");
        compare(r.palettes[0].color3, "#3060C0");
        compare(r.dropped, 5);
        compare(Logic.customList(undefined).palettes, []);
    }

    function test_style() {
        const customs = [Object.assign({ id: "custom-3", name: "Mine" }, makePalette())];
        compare(Logic.styleOf("custom-3", customs), "custom-3");
        compare(Logic.styleOf("custom-4", customs), "");
        compare(Logic.styleOf("soft", customs), "soft");
        compare(Logic.styleOf("normal", customs), "");
        compare(Logic.styleOf("", customs), "");
        compare(Logic.nextId(customs), "custom-4");
        compare(Logic.nextId([]), "custom-1");
    }

    function test_contrast() {
        compare(Logic.contrastProblems(makePalette()), []);
        const dim = makePalette();
        dim.foreground = "#202020";
        compare(Logic.contrastProblems(dim).map(p => p.what), ["text"]);
        const flat = makePalette("#141414");
        compare(Logic.contrastProblems(flat).map(p => p.what), ["accent"]);
        compare(Logic.contrastProblems(flat)[0].min, 3);
    }

    function test_edits() {
        let r = Logic.create([], makePalette(), " Night ");
        verify(r.ok);
        compare(r.id, "custom-1");
        compare(r.list[0].name, "Night");
        compare(Logic.create(r.list, makePalette(), "").error, "name");
        compare(Logic.create(r.list, { background: "#000000" }, "X").error, "palette");
        compare(Logic.create(r.list, null, "X").error, "palette");
        r = Logic.create(r.list, r.list[0], "Copy");
        compare(r.id, "custom-2");
        compare(r.list.length, 2);

        let list = r.list;
        const renamed = Logic.rename(list, "custom-2", "Dawn");
        verify(renamed.ok);
        compare(renamed.list[1].name, "Dawn");
        compare(list[1].name, "Copy");
        compare(Logic.rename(list, "custom-9", "X").error, "unknown");
        compare(Logic.rename(list, "custom-1", "").error, "name");

        const edited = Logic.edit(list, "custom-1", { color12: "#e08040" });
        verify(edited.ok);
        compare(edited.list[0].color12, "#E08040");
        compare(edited.list[0].name, "Night");
        compare(edited.list[0].id, "custom-1");
        const low = Logic.edit(list, "custom-1", { foreground: "#181818" });
        compare(low.error, "contrast");
        compare(low.problems[0].what, "text");
        compare(low.list, list);
        compare(Logic.edit(list, "custom-1", { color1: "blue" }).error, "palette");
        compare(Logic.edit(list, "custom-9", {}).error, "unknown");

        const removed = Logic.remove(list, "custom-1");
        compare(removed.list.map(p => p.id), ["custom-2"]);
        compare(Logic.remove(list, "custom-9").error, "unknown");

        const full = [];
        for (let i = 1; i <= Logic.MAX_CUSTOM; i++)
            full.push(Object.assign({ id: `custom-${i}`, name: `P${i}` }, makePalette()));
        compare(Logic.create(full, makePalette(), "One more").error, "full");
    }

    function test_pywal() {
        const j = JSON.parse(Logic.pywalJson(makePalette()));
        compare(j.special.background, "#101010");
        compare(j.special.foreground, "#F0F0F0");
        compare(j.special.cursor, "#F0F0F0");
        compare(Object.keys(j.colors).length, 16);
        compare(j.colors.color15, "#3060C0");
    }
}
