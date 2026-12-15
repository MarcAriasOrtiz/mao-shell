import QtQuick
import QtTest
import "../../../services/config/configLogic.js" as Logic

TestCase {
    name: "ConfigLogic"

    readonly property var defaults: ({
            version: 2,
            accessibility: { reducedMotion: false, highContrast: false },
            ui: { scale: 1.0, language: "es", modules: [] }
        })

    // --- parse ---------------------------------------------------------------

    function test_parseValidObject() {
        const r = Logic.parse('{"a": 1}');
        verify(r.ok);
        compare(r.value.a, 1);
    }

    function test_parseInvalidJson() {
        const r = Logic.parse('{"a": ');
        verify(!r.ok);
        verify(r.error.startsWith("invalid JSON"));
    }

    function test_parseRejectsNonObjectRoot() {
        verify(!Logic.parse("[1, 2]").ok);
        verify(!Logic.parse("42").ok);
        verify(!Logic.parse("null").ok);
    }

    // --- merge ---------------------------------------------------------------

    function test_mergeWithoutUserReturnsDefaults() {
        const r = Logic.merge(defaults, null);
        compare(r.values, defaults);
        compare(r.errors.length, 0);
    }

    function test_mergeAppliesValidOverrides() {
        const r = Logic.merge(defaults, { accessibility: { reducedMotion: true }, ui: { language: "en" } });
        compare(r.values.accessibility.reducedMotion, true);
        compare(r.values.accessibility.highContrast, false);
        compare(r.values.ui.language, "en");
        compare(r.values.ui.scale, 1.0);
        compare(r.errors.length, 0);
    }

    function test_mergeRejectsWrongTypePerKey() {
        const r = Logic.merge(defaults, { accessibility: { reducedMotion: "yes", highContrast: true } });
        compare(r.values.accessibility.reducedMotion, false, "invalid value falls back to default");
        compare(r.values.accessibility.highContrast, true, "valid sibling is kept");
        compare(r.errors, ["accessibility.reducedMotion: expected boolean, got string"]);
    }

    function test_mergeRejectsWrongTypeForGroup() {
        const r = Logic.merge(defaults, { ui: 5 });
        compare(r.values.ui, defaults.ui);
        compare(r.errors, ["ui: expected object, got number"]);
    }

    function test_mergeReportsUnknownKeys() {
        const r = Logic.merge(defaults, { version: 2, extra: 1, ui: { other: true } });
        compare(r.unknown.sort(), ["extra", "ui.other"]);
        compare(r.errors.length, 0);
    }

    function test_mergeVersionAlwaysFromDefaults() {
        compare(Logic.merge(defaults, { version: 99 }).values.version, 2);
    }

    function test_mergeDoesNotShareReferences() {
        const r = Logic.merge(defaults, null);
        r.values.ui.modules.push("x");
        compare(defaults.ui.modules.length, 0);
    }

    // --- migrate -------------------------------------------------------------

    function test_migrateCurrentVersionIsNoop() {
        const r = Logic.migrate({ version: 2, a: 1 }, 2, {});
        verify(r.ok);
        compare(r.applied.length, 0);
        compare(r.user.a, 1);
    }

    function test_migrateMissingVersionIsCurrent() {
        const r = Logic.migrate({ a: 1 }, 2, {});
        verify(r.ok);
        compare(r.from, 2);
        compare(r.user.version, 2);
    }

    function test_migrateAppliesSteps() {
        const migrations = { 1: u => { u.renamed = u.old; delete u.old; return u; } };
        const r = Logic.migrate({ version: 1, old: true }, 2, migrations);
        verify(r.ok);
        compare(r.applied, ["1->2"]);
        compare(r.user.renamed, true);
        compare(r.user.version, 2);
    }

    function test_migrateMissingStepFails() {
        const r = Logic.migrate({ version: 0 }, 2, {});
        verify(!r.ok);
        compare(r.error, "no migration from version 0");
    }

    function test_migrateNewerVersionFails() {
        const r = Logic.migrate({ version: 3 }, 2, {});
        verify(!r.ok);
        verify(r.error.indexOf("newer") >= 0);
    }

    // --- getPath / setPath ---------------------------------------------------

    function test_getPath() {
        compare(Logic.getPath(defaults, "accessibility.highContrast"), false);
        compare(Logic.getPath(defaults, "accessibility.nope"), undefined);
        compare(Logic.getPath(defaults, "ui.scale.x"), undefined);
    }

    function test_setPathCreatesNestedOverride() {
        const r = Logic.setPath({}, defaults, 2, "accessibility.reducedMotion", true);
        verify(r.ok);
        compare(r.user, { accessibility: { reducedMotion: true }, version: 2 });
    }

    function test_setPathKeepsOtherUserKeys() {
        const user = { version: 2, extra: "kept", ui: { language: "en" } };
        const r = Logic.setPath(user, defaults, 2, "ui.scale", 1.5);
        verify(r.ok);
        compare(r.user.extra, "kept");
        compare(r.user.ui.language, "en");
        compare(r.user.ui.scale, 1.5);
        compare(user.ui.scale, undefined, "input is not modified");
    }

    function test_setPathRejections() {
        verify(!Logic.setPath({}, defaults, 2, "unknown.key", 1).ok);
        verify(!Logic.setPath({}, defaults, 2, "ui", {}).ok);
        verify(!Logic.setPath({}, defaults, 2, "version", 3).ok);
        verify(!Logic.setPath({}, defaults, 2, "", 1).ok);
        const wrong = Logic.setPath({}, defaults, 2, "ui.scale", "big");
        verify(!wrong.ok);
        compare(wrong.error, '"ui.scale" expects number, got string');
    }

    // --- serialize -----------------------------------------------------------

    function test_serializeRoundTrip() {
        const user = { version: 2, ui: { language: "en" } };
        const text = Logic.serialize(user);
        verify(text.endsWith("\n"));
        compare(Logic.parse(text).value, user);
    }

    function test_dashboardPages() {
        compare(Logic.dashboardPages({ version: 2 }), { version: 2 });
        compare(Logic.dashboardPages({ dashboard: { width: 800 } }), { dashboard: { width: 800 } });
        const tiles = [{ type: "clock", w: 2, h: 1 }];
        compare(Logic.dashboardPages({ dashboard: { tiles: tiles, header: false, width: 800 } }),
            { dashboard: { pages: [{ id: "general", tiles: tiles, header: false }], width: 800 } });
        compare(Logic.dashboardPages({ dashboard: { header: true } }), { dashboard: { pages: [{ id: "general", header: true }] } });
        const kept = [{ id: "general" }, { id: "page-1" }];
        compare(Logic.dashboardPages({ dashboard: { tiles: tiles, pages: kept } }), { dashboard: { pages: kept } });
        const user = { dashboard: { tiles: tiles } };
        Logic.dashboardPages(user);
        compare(user, { dashboard: { tiles: tiles } });
    }
}
