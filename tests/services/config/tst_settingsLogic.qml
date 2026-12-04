import QtQuick
import QtTest
import "../../../services/config/settingsLogic.js" as Logic

TestCase {
    name: "SettingsLogic"

    readonly property var defaults: ({ power: { lowPercent: 15, criticalPercent: 5 } })

    function test_catalogue() {
        compare(Logic.sectionIds(), ["language", "accessibility", "weather", "system"]);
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
}
