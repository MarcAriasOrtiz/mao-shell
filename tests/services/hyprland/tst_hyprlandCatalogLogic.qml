import QtQuick
import QtTest
import "../../../services/hyprland/hyprlandCatalogLogic.js" as Logic

// Every option of Hyprland for the advanced list (P5-031 step 6).
TestCase {
    name: "HyprlandCatalogLogic"

    readonly property string answer: JSON.stringify([
        { name: "general:resize_corner", description: "force floating windows to use a corner", default: 0, map: [{ top_right: 2 }, { disable: 0 }], min: 0, max: 2 },
        { name: "misc:col.splash", description: "Changes the color of the splash text.", default: "55ffffff" },
        { name: "input:sensitivity", description: "mouse speed", default: 0, min: -1, max: 1 },
        { name: "general:gaps_in", description: "gaps", default: "5 5 5 5" },
        { name: "debug:vfr", description: "frames", default: true },
        { name: "bad name", default: 1 }, null
    ])
    readonly property var catalog: Logic.parseCatalog(answer)

    function entry(name) {
        return catalog.find(o => o.name === name);
    }

    function test_parse() {
        compare(Logic.parseCatalog("no"), null);
        compare(Logic.parseCatalog("{}"), null);
        compare(catalog.length, 5);
        compare(entry("general:resize_corner").choices, [{ value: 0, text: "disable" }, { value: 2, text: "top right" }]);
        compare(entry("misc:col.splash").color, true);
        compare(entry("misc:col.splash").min, null);
        compare(entry("general:gaps_in").blocked, "windows");
        compare(entry("general:gaps_in").color, false);
        compare(entry("debug:vfr").blocked, "unsafe");
        compare(Logic.categories(catalog), ["debug", "general", "input", "misc"]);
    }

    function test_find() {
        const names = (category, words) => Logic.find(catalog, category, words).map(o => o.name);
        compare(names("general", ""), ["general:resize_corner", "general:gaps_in"]);
        compare(names("", "").length, 5);
        compare(names("general", "splash"), ["misc:col.splash"]);
        compare(names("", "Corner RESIZE"), ["general:resize_corner"]);
        compare(names("", "gaps_in"), ["general:gaps_in"]);
        compare(names("", "mouse"), ["input:sensitivity"]);
        compare(names("", "zzz"), []);
    }

    function test_control() {
        compare(Logic.control(entry("debug:vfr"), "bool"), "toggle");
        compare(Logic.control(entry("general:resize_corner"), "int"), "choice");
        compare(Logic.control(entry("misc:col.splash"), "int"), "text");
    }

    function test_shownText() {
        const plain = entry("input:sensitivity");
        compare(Logic.shownText(entry("misc:col.splash"), "int", 1442840575), "55ffffff");
        compare(Logic.shownText(entry("misc:col.splash"), "int", -1), "-1");
        compare(Logic.shownText(entry("misc:col.splash"), "int", "ff112233"), "ff112233");
        compare(Logic.shownText(plain, "float", 0.30000001), "0.3");
        compare(Logic.shownText(plain, "css", "5 5 5 5"), "5");
        compare(Logic.shownText(plain, "css", "5 6 5 6"), "5 6 5 6");
        compare(Logic.shownText(plain, "gradient", "ff112233 0deg"), "ff112233");
        compare(Logic.shownText(plain, "gradient", "ff112233 ff445566 45deg"), "ff112233 ff445566 45deg");
        compare(Logic.shownText(plain, "vec2", [1, 0.5]), "1 0.5");
        compare(Logic.shownText(plain, "str", "[[EMPTY]]"), "");
        compare(Logic.shownText(plain, "str", undefined), "");
    }

    function test_parseText() {
        const plain = { min: null, max: null, color: false, choices: [] };
        const parse = (kind, text, option) => {
            const r = Logic.parseText(option ?? plain, kind, text);
            return r.error || r.value;
        };
        compare(parse("float", "0,5", entry("input:sensitivity")), 0.5);
        compare(parse("float", "2", entry("input:sensitivity")), "settings.error.range");
        compare(parse("float", ""), "settings.error.number");
        compare(parse("int", "1.5"), "settings.error.number");
        compare(parse("int", "7"), 7);
        compare(parse("int", "55FFffff", entry("misc:col.splash")), "55ffffff");
        compare(parse("int", "rgb(010203)", entry("misc:col.splash")), "ff010203");
        compare(parse("int", "-1", entry("misc:col.splash")), -1);
        compare(parse("int", "red", entry("misc:col.splash")), "settings.hyprlandAdvanced.error.color");
        compare(parse("gradient", "ff112233 ff445566 45deg"), "ff112233 ff445566 45deg");
        compare(parse("gradient", "ff112233"), "ff112233 0deg");
        compare(parse("gradient", ""), "settings.hyprlandAdvanced.error.color");
        compare(parse("vec2", "1, 2"), [1, 2]);
        compare(parse("vec2", "1 0,5"), [1, 0.5]);
        compare(parse("vec2", "1"), "settings.error.type");
        compare(parse("css", "1 2 3 4"), "1 2 3 4");
        compare(parse("css", "1 2"), "settings.error.type");
        compare(parse("str", " Sans "), "Sans");
        compare(parse("str", ""), "");
        // What is shown can always be written back.
        for (const [kind, value] of [["gradient", "ff112233 ff445566 45deg"], ["css", "5 6 7 8"], ["vec2", [3, 4]], ["float", 0.25]])
            compare(parse(kind, Logic.shownText(plain, kind, value)), value);
    }

    function test_wasRefused() {
        compare(Logic.wasRefused(["decoration.blur.size"], "decoration:blur:size"), true);
        compare(Logic.wasRefused(["input:touchpad:tap-to-click"], "input:touchpad:tap-to-click"), true);
        compare(Logic.wasRefused([], "a:b"), false);
    }
}
