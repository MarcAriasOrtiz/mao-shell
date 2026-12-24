import QtQuick
import QtTest
import "../../../modules/settings/fontLogic.js" as Logic

TestCase {
    name: "FontLogic"

    readonly property var families: ["Noto Sans", "noto serif", "JetBrains Mono", "Noto Sans", "", "Inter"]

    function test_defaultFirstAndSorted() {
        compare(Logic.rows(families, "", ""), ["", "Inter", "JetBrains Mono", "Noto Sans", "noto serif"]);
    }

    function test_searchMatchesEveryWord() {
        compare(Logic.rows(families, "noto", ""), ["Noto Sans", "noto serif"]);
        compare(Logic.rows(families, "  NOTO  sans ", ""), ["Noto Sans"]);
        compare(Logic.rows(families, "comic", ""), []);
    }

    function test_chosenMissingStaysListed() {
        compare(Logic.rows(families, "", "Gone Font"), ["", "Gone Font", "Inter", "JetBrains Mono", "Noto Sans", "noto serif"]);
    }

    // Qt.fontFamilies() gives a Qt string list, not an Array.
    function test_qtStringList() {
        const rows = Logic.rows(Qt.fontFamilies(), "", "");
        verify(rows.length > 1, "installed families listed");
        compare(rows[0], "");
    }

    function test_badInput() {
        compare(Logic.rows(null, null, null), [""]);
        compare(Logic.rows([3, "A"], 5, 7), ["", "A"]);
    }
}
