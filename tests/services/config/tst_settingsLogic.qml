import QtQuick
import QtTest
import "../../../services/config/settingsLogic.js" as Logic

TestCase {
    name: "SettingsLogic"

    readonly property var defaults: ({ power: { lowPercent: 15, criticalPercent: 5 } })

    // An editor's list arrives through a signal's `var` parameter as a
    // V4Sequence, not an Array (P5-018 bug: every activity edit was refused);
    // since Qt 6.12.1 as an Array. Either must be taken.
    property var received: null
    signal requested(var list)
    onRequested: list => received = list

    function test_sequenceFromSignal() {
        requested([{ name: "Trabajo", icon: "terminal", dnd: "off" }]);
        const r = Logic.validate("activity.profiles", received, {});
        compare(r.error, "");
        verify(Array.isArray(r.value));
        compare(r.value[0].name, "Trabajo");
        requested([{ app: "code", profile: "Trabajo", restore: true, enabled: false }]);
        compare(Logic.validate("activity.rules", received, {}).value, [{ app: "code", profile: "Trabajo", restore: true, enabled: false }]);
        requested([{ name: "Juego", keyword: "juego", steps: [{ type: "app", id: "steam" }] }]);
        compare(Logic.validate("launcher.actions", received, {}).error, "");
    }

    function test_catalogue() {
        compare(Logic.sectionIds(), ["language", "appearance", "activity", "accessibility", "animations", "icons", "shortcuts", "system", "usage",
            "bars", "windows", "effects", "input", "displays", "hyprlandAdvanced", "hyprlandImport", "wallpaper", "login", "boot", "assistant", "terminal", "launcher", "powerMenu", "notifications", "clipboard", "screenshot",
            "clock", "weather", "timer", "workspaces", "openApps", "favorites", "performance", "audio", "visualizer", "network", "bluetooth", "keyboard"]);
        // Sections of a group are together, and every section has a distinct icon.
        const groups = Logic.SECTIONS.map(s => s.group);
        compare(groups.filter((g, i) => i === 0 || groups[i - 1] !== g), ["general", "desktop", "widgets"]);
        const icons = Logic.SECTIONS.map(s => s.icon);
        compare(new Set(icons).size, icons.length);
        compare(Logic.validate("shortcuts", [], {}).error, "settings.error.readOnly");
        compare(Logic.field("bars.left.widgets"), { path: "bars.left.widgets", block: "left", kind: "widgets", edge: "left" });
        compare(Logic.field("layouts.profiles"), { path: "layouts.profiles", block: "layouts", kind: "layouts" });
        compare(Logic.sectionOf("layouts.profiles"), "bars");
        compare(Logic.validate("layouts.profiles", [], {}).error, "settings.error.readOnly");
        compare(Logic.field("bars.top.visibility").options, ["always", "autohide", "hidden"]);
        compare(Logic.validate("hyprland.decoration:blur:size", 3, {}).error, "settings.error.readOnly");
        compare(Logic.section("nope"), null);
        compare(Logic.field("weather.units").kind, "choice");
        compare(Logic.field("nope"), null);
        compare(Logic.sectionOf("power.alerts"), "system");
        compare(Logic.sectionOf("nope"), "");
        const paths = [];
        for (const s of Logic.SECTIONS)
            for (const f of s.fields)
                paths.push(f.path);
        compare(new Set(paths).size, paths.length);
    }

    function test_toggleAndChoice() {
        compare(Logic.validate("accessibility.reducedMotion", true, defaults), { value: true, error: "" });
        compare(Logic.validate("accessibility.reducedMotion", "yes", defaults).error, "settings.error.type");
        compare(Logic.validate("language", "es", defaults).error, "");
        compare(Logic.validate("language", "fr", defaults).error, "settings.error.option");
        compare(Logic.validate("unknown.path", 1, defaults).error, "settings.error.unknown");
        // -1 is the program's own value; the rest starts at `low`.
        compare(Logic.validate("terminal.fontSize", -1, defaults), { value: -1, error: "" });
        compare(Logic.validate("terminal.fontSize", 3, defaults).error, "settings.error.range");
        compare(Logic.validate("terminal.fontSize", "14", defaults), { value: 14, error: "" });
    }

    function test_numbers() {
        compare(Logic.validate("power.lowPercent", 20, defaults), { value: 20, error: "" });
        compare(Logic.validate("power.lowPercent", "20", defaults), { value: 20, error: "" });
        compare(Logic.validate("power.lowPercent", 19.6, defaults).value, 20);
        compare(Logic.validate("power.lowPercent", 60, defaults).error, "settings.error.range");
        compare(Logic.validate("power.lowPercent", "x", defaults).error, "settings.error.number");
        compare(Logic.validate("power.lowPercent", "", defaults).error, "settings.error.number");
        compare(Logic.validate("power.lowPercent", 5, defaults).error, "settings.error.lowBelowCritical");
        compare(Logic.validate("power.criticalPercent", 15, defaults).error, "settings.error.criticalAboveLow");
        compare(Logic.validate("power.criticalPercent", 10, defaults).error, "");
    }

    function test_text() {
        compare(Logic.validate("weather.city", "  Sant   Cugat ", defaults), { value: "Sant Cugat", error: "" });
        compare(Logic.validate("weather.city", "x".repeat(101), defaults).error, "settings.error.tooLong");
        compare(Logic.validate("weather.city", 3, defaults).error, "settings.error.type");
        compare(Logic.validate("weather.coordinates", "41.39, 2.17", defaults).error, "");
        compare(Logic.validate("weather.coordinates", "", defaults).error, "");
        compare(Logic.validate("weather.coordinates", "95, 2", defaults).error, "settings.error.coordinates");
        compare(Logic.validate("weather.coordinates", "Barcelona", defaults).error, "settings.error.coordinates");
    }

    function test_notifications() {
        compare(Logic.validate("notifications.maxCards", 3, defaults).error, "");
        compare(Logic.validate("notifications.maxCards", 9, defaults).error, "settings.error.range");
        compare(Logic.validate("notifications.dnd.from", " 23:00 ", defaults), { value: "23:00", error: "" });
        compare(Logic.validate("notifications.dnd.to", "24:00", defaults).error, "settings.error.time");
        compare(Logic.validate("notifications.dnd.to", "8:00", defaults).error, "settings.error.time");
        compare(Logic.validate("notifications.dnd.exceptions", ["Spotify", "Spotify", "Signal"], defaults), { value: ["Spotify", "Signal"], error: "" });
        compare(Logic.validate("notifications.dnd.exceptions", ["", "x"], defaults).error, "settings.error.app");
        compare(Logic.validate("notifications.dnd.exceptions", "Spotify", defaults).error, "settings.error.type");
        compare(Logic.validate("notifications.rules", [{ app: "Steam", urgency: "low" }, { app: "mail", kind: "error" }], defaults),
            { value: [{ app: "Steam", urgency: "low" }, { app: "mail", kind: "error" }], error: "" });
        compare(Logic.validate("notifications.rules", [{ app: "Steam", urgency: "loud" }], defaults).error, "settings.error.rule");
        compare(Logic.validate("notifications.rules", [{ app: "Steam" }], defaults).value, []);
        compare(Logic.validate("notifications.rules", [{ urgency: "low" }], defaults).error, "settings.error.rule");
        compare(Logic.validate("notifications.rules", [{ app: "a", urgency: "low" }, { app: "A", kind: "info" }], defaults).value, [{ app: "A", kind: "info" }]);
    }

    function test_listLike() {
        // What a typed QML argument turns an array into: an indexed object.
        const listLike = { length: 2, 0: "Signal", 1: "Steam" };
        compare(Logic.validate("notifications.dnd.exceptions", listLike, defaults), { value: ["Signal", "Steam"], error: "" });
        compare(Logic.list("x"), null);
        compare(Logic.list(null), null);
    }

    function test_blocks() {
        // Consecutive fields with the same block share a card; no block is split.
        compare(Logic.blocks(Logic.section("launcher")).map(b => [b.id, b.fields.length]), [["place", 2], ["size", 2], ["backdrop", 2], ["actions", 1]]);
        compare(Logic.blocks(Logic.section("clipboard")).map(b => [b.id, b.fields.length]), [["", 2]]);
        compare(Logic.blocks(null), []);
        for (const s of Logic.SECTIONS) {
            const ids = Logic.blocks(s).map(b => b.id);
            compare(new Set(ids).size, ids.length, s.id);
            compare(Logic.blocks(s).reduce((n, b) => n + b.fields.length, 0), s.fields.length, s.id);
        }
    }

    function test_icons() {
        compare(Logic.validate("icons.base", ["volume", "wifi", "volume"], defaults), { value: ["volume", "wifi"], error: "" });
        compare(Logic.validate("icons.base", ["../x"], defaults).error, "settings.error.icon");
        compare(Logic.validate("icons.base", "volume", defaults).error, "settings.error.type");
        compare(Logic.validate("icons.custom", false, defaults).error, "");
    }

    function test_favorites() {
        compare(Logic.validate("favorites.apps", ["kitty", " firefox ", "kitty"], {}), { value: ["kitty", "firefox"], error: "" });
        compare(Logic.validate("favorites.apps", ["kitty", ""], {}).error, "settings.error.type");
        compare(Logic.validate("favorites.apps", "kitty", {}).error, "settings.error.type");
        compare(Logic.validate("favorites.apps", Array.from({ length: 13 }, (_, i) => `a${i}`), {}).error, "settings.error.tooMany");
        compare(Logic.validate("favorites.icons", false, {}), { value: false, error: "" });
    }

    function test_widgetSections() {
        compare(Logic.sectionForWidget("clock"), "clock");
        compare(Logic.sectionForWidget("open-apps"), "openApps");
        compare(Logic.sectionForWidget("tray"), "bars");
        compare(Logic.sectionOf("audio.step"), "audio");
        compare(Logic.validate("audio.step", 30, {}).error, "settings.error.range");
    }

    function test_knownApps() {
        compare(Logic.knownApps(["Steam", "mail", "Steam"], ["Signal"], [{ app: "Discord" }, null]), ["Discord", "mail", "Signal", "Steam"]);
        compare(Logic.knownApps(null, null, null), []);
        compare(Logic.ruleOf([{ app: "steam", urgency: "low" }], "Steam"), { urgency: "low", kind: "" });
        compare(Logic.ruleOf([], "x"), { urgency: "", kind: "" });
    }

    function test_search() {
        const entries = [
            { section: "weather", path: "", label: "Tiempo", description: "Previsión", sectionTitle: "Tiempo" },
            { section: "weather", path: "weather.units", label: "Unidades", description: "Temperatura", sectionTitle: "Tiempo", keywords: "Celsius y km/h Fahrenheit y mph" },
            { section: "accessibility", path: "accessibility.reducedMotion", label: "Reducir animaciones", description: "Menos movimiento", sectionTitle: "Accesibilidad" }
        ];
        compare(Logic.search(entries, "", 8), []);
        compare(Logic.search(entries, "tiempo", 8).map(e => e.path), ["", "weather.units"]);
        compare(Logic.search(entries, "fahrenheit", 8).map(e => e.path), ["weather.units"]);
        compare(Logic.search(entries, "ANIMACION", 8).map(e => e.path), ["accessibility.reducedMotion"]);
        compare(Logic.search(entries, "tiempo unidades", 8).map(e => e.path), ["weather.units"]);
        compare(Logic.search(entries, "tiempo", 1).length, 1);
    }

    function test_fontField() {
        compare(Logic.validate("fonts.interface", "  Inter ", {}), { value: "Inter", error: "" });
        compare(Logic.validate("fonts.numbers", "", {}), { value: "", error: "" });
        compare(Logic.validate("fonts.headings", 3, {}).error, "settings.error.type");
        compare(Logic.validate("fonts.headings", "x".repeat(129), {}).error, "settings.error.tooLong");
    }
}
