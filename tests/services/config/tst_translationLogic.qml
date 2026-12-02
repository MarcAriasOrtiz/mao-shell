import QtQuick
import QtTest
import "../../../services/config/translationLogic.js" as Logic

TestCase {
    name: "TranslationLogic"

    function test_chooseLanguage() {
        compare(Logic.chooseLanguage("auto", ["es-Latn-ES", "es"]).language, "es");
        compare(Logic.chooseLanguage("auto", ["en-Latn-US", "en"]).language, "en");
        compare(Logic.chooseLanguage("auto", ["fr-FR", "en"]).language, "en");
        compare(Logic.chooseLanguage("auto", ["fr_FR"]).language, "es");
        compare(Logic.chooseLanguage("auto", ["C"]).language, "es");
        compare(Logic.chooseLanguage("auto", undefined).language, "es");
        compare(Logic.chooseLanguage("en", ["es"]), { language: "en", error: "" });
        const bad = Logic.chooseLanguage("../x", ["en"]);
        compare(bad.language, "en");
        verify(bad.error !== "");
    }

    function test_localeMatches() {
        verify(Logic.localeMatches("es_ES", "es"));
        verify(!Logic.localeMatches("es_ES", "en"));
        verify(!Logic.localeMatches("C", "es"));
    }

    function test_parse() {
        compare(Logic.parse('{"a": "x"}'), { ok: true, strings: { a: "x" }, errors: [] });
        const mixed = Logic.parse('{"a": "x", "b": 1}');
        compare(mixed.strings, { a: "x" });
        compare(mixed.errors.length, 1);
        for (const bad of ["{", "[]", "null", '"x"', ""])
            verify(!Logic.parse(bad).ok, bad);
    }

    function test_lookup() {
        compare(Logic.lookup([{ a: "1" }, { a: "2", b: "3" }], "a"), { text: "1", index: 0 });
        compare(Logic.lookup([{ a: "1" }, { b: "3" }], "b"), { text: "3", index: 1 });
        compare(Logic.lookup([{}, {}], "toString"), { text: "toString", index: -1 });
    }

    function test_format() {
        compare(Logic.format("{a} and {b}", { a: "{b}", b: 2 }), "{b} and 2");
        compare(Logic.format("{missing}", {}), "{missing}");
        compare(Logic.format("{toString}", {}), "{toString}");
        compare(Logic.format("plain", undefined), "plain");
        compare(Logic.format("{a}", { a: "$&" }), "$&");
    }

    function test_withoutWeekday() {
        compare(Logic.withoutWeekday("dddd, d 'de' MMMM 'de' yyyy"), "d 'de' MMMM 'de' yyyy");
        compare(Logic.withoutWeekday("dddd, MMMM d, yyyy"), "MMMM d, yyyy");
        compare(Logic.withoutWeekday("dddd, d MMMM yyyy"), "d MMMM yyyy");
    }
}
