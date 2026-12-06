import QtQuick
import QtTest
import "../../../services/layout/layoutLogic.js" as Logic

TestCase {
    name: "LayoutLogic"

    readonly property var bars: ({
        top: { visibility: "always", widgets: [{ type: "clock", id: "clock", section: "end" }, { type: "updates", section: "start" }] },
        bottom: { visibility: "autohide", widgets: [{ type: "media", id: "media", section: "center" }] },
        left: { visibility: "hidden", widgets: [] },
        right: { visibility: "always", widgets: [{ type: "tray", id: "tray", section: "end" }] }
    })

    function names(profiles) {
        return profiles.map(p => p.name);
    }

    function test_names() {
        compare(Logic.cleanName("  Mi\tdistribución  "), "Mi distribución");
        compare(Logic.nameError([], "", null), "layout.error.noName");
        compare(Logic.nameError([], "   ", null), "layout.error.noName");
        compare(Logic.nameError([], "x".repeat(41), null), "layout.error.longName");
        compare(Logic.nameError([{ name: "Trabajo", bars: {} }], "trabajo", null), "layout.error.exists");
        compare(Logic.nameError([{ name: "Trabajo", bars: {} }], "TRABAJO", "Trabajo"), "");
        compare(Logic.nameError([], "$(touch PWNED)", null), "");
    }

    function test_snapshot() {
        const s = Logic.snapshot(bars);
        compare(Object.keys(s), ["top", "bottom", "left", "right"]);
        compare(s.top.widgets.map(w => w.id), ["top-1", "clock"]);
        compare(s.left, { visibility: "hidden", widgets: [] });
        compare(Logic.snapshot({}).top, { visibility: "always", widgets: [] });
        verify(Logic.same(bars, s));
        verify(!Logic.same(bars, Logic.snapshot({})));
    }

    function test_saveAndList() {
        let r = Logic.save([], " Trabajo ", bars);
        compare(r.error, "");
        compare(names(r.profiles), ["Trabajo"]);
        compare(r.profiles[0].bars, Logic.snapshot(bars));
        compare(Logic.save(r.profiles, "trabajo", bars).error, "layout.error.exists");
        r = Logic.save(r.profiles, "Juegos", {});
        const list = Logic.entries(r.profiles, "Trabajo", bars);
        compare(list, [
            { name: "Trabajo", valid: true, active: true, current: true },
            { name: "Juegos", valid: true, active: false, current: false }
        ]);
        let many = [];
        for (let i = 0; i < Logic.MAX_PROFILES; i++)
            many = Logic.save(many, `p${i}`, bars).profiles;
        compare(Logic.save(many, "uno más", bars).error, "layout.error.tooMany");
    }

    function test_editSteps() {
        const start = Logic.save(Logic.save([], "A", bars).profiles, "B", {}).profiles;
        compare(names(Logic.rename(start, "a", "Casa").profiles), ["Casa", "B"]);
        compare(Logic.rename(start, "A", "b").error, "layout.error.exists");
        compare(Logic.rename(start, "Z", "C").error, "layout.error.notFound");
        compare(names(Logic.duplicate(start, "A").profiles), ["A", "A 2", "B"]);
        compare(names(Logic.duplicate(Logic.duplicate(start, "A").profiles, "A").profiles), ["A", "A 3", "A 2", "B"]);
        compare(names(Logic.remove(start, "b").profiles), ["A"]);
        compare(Logic.remove(start, "Z").error, "layout.error.notFound");
        const updated = Logic.update(start, "B", bars);
        verify(Logic.same(updated.profiles[1].bars, bars));
        // The arguments are not changed.
        compare(names(start), ["A", "B"]);
    }

    function test_invalidProfilesAreNeverApplied() {
        const good = Logic.save([], "Bien", bars).profiles[0];
        const unknownType = JSON.parse(JSON.stringify(good));
        unknownType.name = "Tipo";
        unknownType.bars.top.widgets.push({ type: "nope", id: "x" });
        const wrongBar = JSON.parse(JSON.stringify(good));
        wrongBar.name = "Barra";
        wrongBar.bars.left.widgets = [{ type: "window-title", id: "t" }];
        const duplicateId = JSON.parse(JSON.stringify(good));
        duplicateId.name = "Ids";
        duplicateId.bars.left.widgets = [{ type: "clock", id: "clock" }];
        const badVisibility = JSON.parse(JSON.stringify(good));
        badVisibility.name = "Vis";
        badVisibility.bars.top.visibility = "sometimes";
        const noBars = { name: "Nada", bars: "x" };
        const saved = [good, unknownType, wrongBar, duplicateId, badVisibility, noBars, { name: 5 }, null, { name: "  ", bars: {} }];
        compare(Logic.entries(saved, "", bars).map(e => `${e.name}:${e.valid}`),
            ["Bien:true", "Tipo:false", "Barra:false", "Ids:false", "Vis:false", "Nada:false"]);
        compare(Logic.applied(saved, "bien").error, "");
        compare(Logic.applied(saved, "bien").name, "Bien");
        verify(Logic.same(Logic.applied(saved, "Bien").bars, bars));
        for (const name of ["Tipo", "Barra", "Ids", "Vis", "Nada"]) {
            compare(Logic.applied(saved, name).error, "layout.error.invalid");
            compare(Logic.applied(saved, name).bars, null);
        }
        compare(Logic.applied(saved, "Z").error, "layout.error.notFound");
        compare(Logic.entries(undefined, "", bars), []);
    }
}
