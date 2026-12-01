import QtQuick
import QtTest
import "../../core/moduleRegistry.js" as Registry

TestCase {
    name: "ModuleRegistry"

    function test_builtInRegistryIsValid() {
        const built = Registry.build(Registry.MODULES, null);
        compare(built.errors, []);
        compare(built.entries.length, Registry.MODULES.length);
    }

    function test_validateEntry() {
        compare(Registry.validateEntry({ name: "bar", path: "modules/bar/Bar.qml", kind: "screen" }), "");
        compare(Registry.validateEntry({ name: "control-center", path: "modules/control-center/Main.qml", kind: "global" }), "");
        verify(Registry.validateEntry(null) !== "");
        verify(Registry.validateEntry({ name: "Bar", path: "a.qml", kind: "global" }) !== "");
        verify(Registry.validateEntry({ name: "bar", path: "a.qml", kind: "panel" }) !== "");
        verify(Registry.validateEntry({ name: "bar", path: "a.js", kind: "global" }) !== "");
    }

    function test_pathsMustStayInsideTheShell() {
        verify(Registry.isSafePath("tests/modules/ProbeModule.qml"));
        verify(!Registry.isSafePath("/etc/evil.qml"));
        verify(!Registry.isSafePath("../outside.qml"));
        verify(!Registry.isSafePath("modules/../../outside.qml"));
        verify(!Registry.isSafePath("modules/bar/Bar.qml;rm"));
        verify(!Registry.isSafePath(42));
    }

    function test_devEntry() {
        compare(Registry.devEntry("", ""), { entry: null, error: "" });
        compare(Registry.devEntry("tests/modules/ProbeModule.qml", "").entry,
                { name: "dev", path: "tests/modules/ProbeModule.qml", kind: "global" });
        compare(Registry.devEntry("tests/modules/ProbeModule.qml", "screen").entry.kind, "screen");
        const badPath = Registry.devEntry("../x.qml", "global");
        compare(badPath.entry, null);
        verify(badPath.error !== "");
        const badKind = Registry.devEntry("tests/modules/ProbeModule.qml", "panel");
        compare(badKind.entry, null);
        verify(badKind.error !== "");
    }

    function test_buildSkipsInvalidAndDuplicates() {
        const built = Registry.build([
            { name: "a", path: "a.qml", kind: "global" },
            { name: "a", path: "b.qml", kind: "screen" },
            { name: "c", path: "/c.qml", kind: "global" }
        ], Registry.devEntry("d.qml", "screen"));
        compare(built.entries.map(e => e.name), ["a", "dev"]);
        compare(built.errors.length, 2);
        compare(Registry.ofKind(built.entries, "screen").map(e => e.name), ["dev"]);
        compare(Registry.ofKind(built.entries, "global").map(e => e.name), ["a"]);
    }

    function test_buildReportsInvalidDevModule() {
        const built = Registry.build([], Registry.devEntry("../x.qml", ""));
        compare(built.entries, []);
        compare(built.errors.length, 1);
    }

    function test_disabledNames() {
        const entries = [{ name: "bar", path: "b.qml", kind: "screen" }];
        compare(Registry.disabledNames([], entries), { names: [], errors: [] });
        compare(Registry.disabledNames(["bar"], entries), { names: ["bar"], errors: [] });
        const mixed = Registry.disabledNames(["bar", 3, "nope"], entries);
        compare(mixed.names, ["bar", "nope"]);
        compare(mixed.errors.length, 2);
        compare(Registry.disabledNames("bar", entries), { names: [], errors: [] });
    }
}
