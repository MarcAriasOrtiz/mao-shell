import QtQuick
import QtTest
import "../../../services/config/barSettingsLogic.js" as Logic
import "../../../services/config/settingsLogic.js" as Settings

TestCase {
    name: "BarSettingsLogic"

    readonly property var bars: ({
        top: { widgets: [
            { type: "clock", id: "clock", section: "end" },
            { type: "updates", id: "updates", section: "start" },
            { type: "window-title", id: "title", section: "center" },
            { type: "workspaces", id: "ws", section: "center" }
        ] },
        bottom: { widgets: [{ type: "media", id: "media", section: "center" }] },
        left: { widgets: [] },
        right: { widgets: [{ type: "tray" }] }
    })

    function ids(list) {
        return list.map(w => `${w.section}:${w.id}`);
    }

    function test_typesFor() {
        verify(Logic.typesFor("top").includes("window-title"));
        verify(!Logic.typesFor("left").includes("window-title"));
        verify(Logic.typesFor("left").includes("clock"));
        verify(!Logic.typesFor("top").includes("dev"));
    }

    function test_entriesInEditorOrder() {
        const rows = Logic.entries(bars, "top");
        compare(ids(rows), ["start:updates", "center:title", "center:ws", "end:clock"]);
        compare(rows[3].settings, { format: "HH:mm" });
        compare(rows[3].options, [{ key: "format", kind: "text", max: 32 }]);
        compare(rows[1].options[0], { key: "maxWidth", kind: "number", min: 40, max: 1200 });
        // A missing id gets its default.
        compare(Logic.entries(bars, "right")[0].id, "right-0");
        compare(Logic.entries(undefined, "top"), []);
    }

    function test_moveInsideAndAcrossSections() {
        compare(ids(Logic.move(bars, "top", "ws", -1).list), ["start:updates", "center:ws", "center:title", "end:clock"]);
        compare(ids(Logic.move(bars, "top", "title", -1).list), ["start:updates", "start:title", "center:ws", "end:clock"]);
        compare(ids(Logic.move(bars, "top", "ws", 1).list), ["start:updates", "center:title", "end:ws", "end:clock"]);
        compare(ids(Logic.move(bars, "top", "clock", 1).list), ["start:updates", "center:title", "center:ws", "end:clock"]);
        compare(Logic.move(bars, "top", "nope", 1).error, "settings.error.widget");
        compare(Logic.move(bars, "top", "ws", 2).error, "settings.error.widget");
        // The arguments are never changed.
        compare(bars.top.widgets[3].section, "center");
    }

    function test_addRemoveShow() {
        const added = Logic.add(bars, "top", "clock");
        compare(added.error, "");
        compare(added.list[4], { type: "clock", id: "clock-2", section: "end" });
        compare(Logic.add(bars, "left", "window-title").error, "settings.error.widgetBar");
        compare(Logic.add(bars, "left", "nope").error, "settings.error.widget");
        compare(ids(Logic.remove(bars, "top", "title").list), ["start:updates", "center:ws", "end:clock"]);
        compare(Logic.show(bars, "top", "clock", false).list[3].enabled, false);
        compare(Logic.show({ top: { widgets: [{ type: "clock", id: "c", enabled: false }] } }, "top", "c", true).list[0].enabled, undefined);
        compare(Logic.show(bars, "top", "clock", "no").error, "settings.error.widget");
    }

    function test_options() {
        compare(Logic.setOption(bars, "top", "title", "maxWidth", "500").list[1].settings, { maxWidth: 500 });
        compare(Logic.setOption(bars, "top", "title", "maxWidth", 5000).error, "settings.error.range");
        compare(Logic.setOption(bars, "top", "title", "maxWidth", "wide").error, "settings.error.number");
        compare(Logic.setOption(bars, "top", "title", "colour", 1).error, "settings.error.unknown");
        compare(Logic.setOption(bars, "top", "clock", "format", " HH:mm:ss ").list[3].settings, { format: "HH:mm:ss" });
        compare(Logic.setOption(bars, "top", "clock", "format", "").error, "settings.error.type");
        // The default value removes the setting.
        const custom = { top: { widgets: [{ type: "clock", id: "c", settings: { format: "hh:mm" } }] } };
        compare(Logic.setOption(custom, "top", "c", "format", "HH:mm").list[0].settings, undefined);
        const perf = { top: { widgets: [{ type: "performance", id: "p" }] } };
        compare(Logic.setOption(perf, "top", "p", "gpu", false).list[0].settings, { gpu: false });
        compare(Logic.setOption(perf, "top", "p", "gpu", "no").error, "settings.error.type");
    }

    function test_moveToBar() {
        const moved = Logic.moveToBar(bars, "top", "clock", "left");
        compare(moved.error, "");
        compare(ids(moved.from), ["start:updates", "center:title", "center:ws"]);
        compare(ids(moved.to), ["end:clock"]);
        compare(Logic.moveToBar(bars, "top", "title", "right").error, "settings.error.widgetBar");
        compare(Logic.moveToBar(bars, "top", "clock", "top").error, "settings.error.widget");
    }

    function test_check() {
        compare(Logic.check(bars, "top", bars.top.widgets).error, "");
        compare(Logic.check(bars, "left", [{ type: "clock", id: "media" }]).error, "settings.error.widgetId");
        compare(Logic.check(bars, "left", [{ type: "window-title", id: "x" }]).error, "settings.error.widgetBar");
        compare(Logic.check(bars, "left", [{ type: "nope", id: "x" }]).error, "settings.error.widget");
        compare(Logic.check(bars, "left", [{ type: "clock", id: "x", settings: { format: 3 } }]).error, "settings.error.widgetOption");
        compare(Logic.check(bars, "left", [{ type: "clock", id: "x", section: "middle" }]).error, "settings.error.widget");
        compare(Logic.check(bars, "left", [{ type: "clock", id: "x" }, { type: "clock", id: "x" }]).error, "settings.error.widget");
        compare(Logic.check(bars, "left", "clock").error, "settings.error.type");
        compare(Logic.check(bars, "middle", []).error, "settings.error.type");
        // Missing ids are written out.
        compare(Logic.check(bars, "left", [{ type: "clock" }]).value, [{ type: "clock", id: "left-0" }]);
        // Through the catalogue.
        compare(Settings.validate("bars.left.widgets", [{ type: "clock", id: "media" }], { bars: bars }).error, "settings.error.widgetId");
        compare(Settings.validate("bars.left.visibility", "autohide", { bars: bars }).error, "");
        compare(Settings.validate("bars.left.visibility", "sometimes", { bars: bars }).error, "settings.error.option");
    }
}
