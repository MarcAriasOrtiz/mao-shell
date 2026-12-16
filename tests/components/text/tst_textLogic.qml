import QtQuick
import QtTest
import "../../../components/text/textLogic.js" as Logic

TestCase {
    name: "TextLogic"

    function test_sizeTokens() {
        compare(Logic.sizeToken("sm"), "textSizeSm");
        compare(Logic.sizeToken("normal"), "textSize");
        compare(Logic.sizeToken("lg"), "textSizeLg");
        compare(Logic.sizeToken("xl"), "textSizeXl");
        compare(Logic.sizeToken("display"), "textSizeDisplay");
    }

    function test_toneTokens() {
        compare(Logic.toneToken("normal"), "text");
        compare(Logic.toneToken("muted"), "textMuted");
        compare(Logic.toneToken("disabled"), "textDisabled");
    }

    function test_unknownVariantsAreRejected() {
        compare(Logic.sizeToken("huge"), "");
        compare(Logic.sizeToken(""), "");
        compare(Logic.sizeToken(undefined), "");
        compare(Logic.sizeToken(12), "");
        compare(Logic.toneToken("error"), "");
        compare(Logic.toneToken(null), "");
    }

    function test_inheritedObjectKeysAreRejected() {
        compare(Logic.sizeToken("toString"), "");
        compare(Logic.toneToken("constructor"), "");
    }

    function test_defaultsAreValid() {
        verify(Logic.sizeToken(Logic.DEFAULT_SIZE) !== "");
        verify(Logic.toneToken(Logic.DEFAULT_TONE) !== "");
    }
}
