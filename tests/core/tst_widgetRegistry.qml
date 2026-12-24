import QtQuick
import QtTest
import "../../core/widgetRegistry.js" as Widgets

TestCase {
    name: "WidgetRegistry"

    readonly property var clock: ({ type: "clock", path: "modules/bar/widgets/Clock.qml", orientations: ["horizontal", "vertical"], defaults: { format: "HH:mm", seconds: false } })
    readonly property var wide: ({ type: "wide", path: "modules/bar/widgets/Wide.qml", orientations: ["horizontal"], defaults: {} })

    function registry() {
        return Widgets.buildRegistry([clock, wide], null);
    }

    function test_builtInRegistryIsValid() {
        compare(Widgets.buildRegistry(Widgets.WIDGETS, null).errors, []);
    }

    function test_powerButton() {
        const power = Widgets.buildRegistry(Widgets.WIDGETS, null).types.power;
        compare(power.path, "modules/bar/widgets/PowerButton.qml");
        compare(power.orientations, ["horizontal", "vertical"]);
        compare(power.defaults, {});
        const bars = { left: { widgets: [{ type: "power", id: "p" }] }, top: { widgets: [{ type: "power", id: "q" }] } };
        const edges = Widgets.normalize(bars, Widgets.buildRegistry(Widgets.WIDGETS, null)).edges;
        compare([edges.left.length, edges.top.length], [1, 1]);
    }

    function test_utilityWidgets() {
        const types = Widgets.buildRegistry(Widgets.WIDGETS, null).types;
        for (const type of ["screenshot", "clipboard", "dnd", "keep-awake", "keyboard-layout"])
            compare(types[type].orientations, ["horizontal", "vertical"], type);
        compare(types.screenshot.shared, "screenshotWidget");
        compare(types["keyboard-layout"].shared, "keyboard");
    }

    function test_sharedGroups() {
        const types = Widgets.buildRegistry(Widgets.WIDGETS, null).types;
        compare([types.clock.shared, types.clock.defaults], ["clock", {}]);
        compare(Widgets.buildRegistry([{ type: "x", path: "a/X.qml", orientations: ["horizontal"], defaults: {}, shared: "a.b" }], null).errors, ['widget "x": invalid shared group']);
        const out = Widgets.normalize({ top: { widgets: [{ type: "clock", id: "c" }] } }, Widgets.buildRegistry(Widgets.WIDGETS, null));
        compare(out.edges.top[0].shared, "clock");
    }

    function test_liftOptions() {
        const user = {
            version: 1,
            audio: { step: 10 },
            bars: { top: { widgets: [
                { type: "clock", id: "c1", settings: { format: "hh:mm" } },
                { type: "clock", id: "c2", settings: { format: "HH:mm:ss" } },
                { type: "audio", id: "a", settings: { step: 2, percent: false } },
                { type: "window-title", id: "t", settings: { maxWidth: 500 } }
            ] } },
            layouts: { profiles: [{ name: "p", bars: { left: { widgets: [{ type: "workspaces", settings: { minimum: 3 } }] } } }] }
        };
        const out = Widgets.liftOptions(user);
        compare(out.clock, { format: "hh:mm" });
        compare(out.audio, { step: 10, percent: false });
        compare(out.bars.top.widgets.map(w => w.settings), [undefined, undefined, undefined, { maxWidth: 500 }]);
        compare(out.layouts.profiles[0].bars.left.widgets[0].settings, undefined);
        compare(out.workspaces, undefined);
        // The argument is not changed.
        compare(user.bars.top.widgets[0].settings, { format: "hh:mm" });
        compare(Widgets.liftOptions({ version: 1 }), { version: 1 });
    }

    function test_registryValidation() {
        const built = Widgets.buildRegistry([
            clock,
            clock,
            { type: "Bad", path: "x.qml", orientations: ["horizontal"], defaults: {} },
            { type: "abs", path: "/x.qml", orientations: ["horizontal"], defaults: {} },
            { type: "dir", path: "x.qml", orientations: ["diagonal"], defaults: {} },
            { type: "nodef", path: "x.qml", orientations: ["vertical"] },
            { type: "nosize", path: "x.qml", orientations: ["vertical"], defaults: { w: 10 }, size: "w" },
            { type: "sized", path: "x.qml", orientations: ["vertical"], defaults: { w: 10 }, limits: { w: [5, 50] }, size: "w" }
        ], Widgets.devWidget("tests/widgets/LabelWidget.qml"));
        compare(Object.keys(built.types).sort(), ["clock", "dev", "sized"]);
        compare(built.errors.length, 6);
    }

    function test_devWidget() {
        compare(Widgets.devWidget(""), { entry: null, error: "" });
        compare(Widgets.devWidget("tests/widgets/LabelWidget.qml").entry.orientations, ["horizontal", "vertical"]);
        const bad = Widgets.devWidget("../x.qml");
        compare(bad.entry, null);
        verify(bad.error !== "");
    }

    function test_emptyDistribution() {
        const out = Widgets.normalize({}, registry());
        compare(out.edges, { top: [], bottom: [], left: [], right: [] });
        compare(out.errors, []);
        compare(Widgets.normalize(undefined, registry()).errors, []);
    }

    function test_validDistributionKeepsOrderAndDefaults() {
        const out = Widgets.normalize({
            top: { widgets: [
                { type: "clock", id: "c1", section: "end", settings: { seconds: true } },
                { type: "wide" }
            ] },
            left: { widgets: [{ type: "clock", id: "c2", section: "center" }] }
        }, registry());
        compare(out.errors, []);
        compare(out.edges.top.length, 2);
        compare(out.edges.top[0], { type: "clock", id: "c1", section: "end", settings: { format: "HH:mm", seconds: true }, shared: "", path: "modules/bar/widgets/Clock.qml" });
        compare(out.edges.top[1].id, "top-1");
        compare(out.edges.top[1].section, "start");
        compare(out.edges.left[0].settings, { format: "HH:mm", seconds: false });
    }

    function test_disabledWidgetsAreLeftOut() {
        const out = Widgets.normalize({ top: { widgets: [{ type: "clock", enabled: false }, { type: "clock", id: "on" }] } }, registry());
        compare(out.errors, []);
        compare(out.edges.top.map(w => w.id), ["on"]);
    }

    function test_invalidEntriesAreSkipped() {
        const out = Widgets.normalize({
            top: { widgets: [
                "clock",
                { type: "nope" },
                { type: "clock", id: "" },
                { type: "clock", id: "a", section: "middle" },
                { type: "clock", id: "b", enabled: "yes" },
                { type: "clock", id: "ok" },
                { type: "clock", id: "ok" }
            ] },
            right: { widgets: [{ type: "wide" }] },
            bottom: { widgets: {} }
        }, registry());
        compare(out.edges.top.map(w => w.id), ["ok"]);
        compare(out.edges.right, []);
        compare(out.edges.bottom, []);
        compare(out.errors.length, 8);
    }

    function test_badSettingsFallBackToDefaults() {
        const out = Widgets.normalize({ top: { widgets: [
            { type: "clock", id: "a", settings: { format: 24, extra: true } },
            { type: "clock", id: "b", settings: "HH:mm" }
        ] } }, registry());
        compare(out.edges.top[0].settings, { format: "HH:mm", seconds: false });
        compare(out.edges.top[1].settings, { format: "HH:mm", seconds: false });
        compare(out.errors.length, 3);
    }

    function test_settingsAreCopies() {
        const reg = registry();
        const out = Widgets.normalize({ top: { widgets: [{ type: "clock", id: "a" }] } }, reg);
        out.edges.top[0].settings.format = "changed";
        compare(reg.types.clock.defaults.format, "HH:mm");
    }

    function test_sectionWidgets() {
        const list = [{ id: "a", section: "start" }, { id: "b", section: "end" }, { id: "c", section: "start" }];
        compare(Widgets.sectionWidgets(list, "start").map(w => w.id), ["a", "c"]);
        compare(Widgets.sectionWidgets(undefined, "end"), []);
    }
}
