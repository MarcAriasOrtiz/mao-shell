import QtQuick
import QtTest
import "../../../services/tray/trayLogic.js" as Logic

TestCase {
    name: "TrayLogic"

    function test_clean() {
        compare(Logic.clean("  a\u0001b \n c "), "a b c");
        compare(Logic.clean("<b>Bold</b> &amp; <i>it</i>"), "Bold & it");
        compare(Logic.clean(null), "");
        compare(Logic.clean("x".repeat(300)).length, 200);
        compare(Logic.clean("abcdef", 4), "abc…");
    }

    function test_menuText() {
        compare(Logic.menuText("_Open"), "Open");
        compare(Logic.menuText("Save__as"), "Save_as");
        compare(Logic.menuText("A_b__c"), "Ab_c");
    }

    function test_enums() {
        compare(Logic.statusName(0), "passive");
        compare(Logic.statusName(2), "needsAttention");
        compare(Logic.statusName(9), "active");
        compare(Logic.categoryName(1), "communications");
        compare(Logic.buttonName(1), "checkbox");
        compare(Logic.buttonName(undefined), "none");
    }

    function test_keys() {
        compare(Logic.keys(["a", "b", "a", "", "a"]), ["a", "b", "a#2", "item", "a#3"]);
        compare(Logic.keys([]), []);
    }

    function test_iconSource() {
        compare(Logic.iconSource("image://icon/foo"), "image://icon/foo");
        compare(Logic.iconSource("/usr/share/x.png"), "/usr/share/x.png");
        compare(Logic.iconSource("http://example.com/x.png"), "");
        compare(Logic.iconSource(""), "");
    }

    function test_shown() {
        compare(Logic.shown({ id: "a", status: "active" }, [], false), true);
        compare(Logic.shown({ id: "a", status: "active" }, ["a"], true), false);
        compare(Logic.shown({ id: "a", status: "passive" }, [], false), false);
        compare(Logic.shown({ id: "a", status: "passive" }, [], true), true);
        compare(Logic.shown({ id: "a", status: "needsAttention" }, undefined, false), true);
    }

    function test_withHidden() {
        compare(Logic.withHidden([], "a", true), ["a"]);
        compare(Logic.withHidden(["a"], "a", true), ["a"]);
        compare(Logic.withHidden(["a", "b"], "a", false), ["b"]);
        compare(Logic.withHidden(["a", 3], "b", true), ["a", "b"]);
        compare(Logic.withHidden([], "", true), null);
        compare(Logic.withHidden([], "a\u0001", true), null);
        const many = [];
        for (let i = 0; i < 100; i++)
            many.push(`id${i}`);
        const next = Logic.withHidden(many, "new", true);
        compare(next.length, 100);
        compare(next[99], "new");
    }

    function test_entrySummary() {
        compare(Logic.entrySummary({ text: "_Open", icon: "image://icon/x", enabled: true, isSeparator: false, buttonType: 0, checkState: 0, hasChildren: false }),
            { text: "Open", icon: "image://icon/x", enabled: true, separator: false, button: "none", checked: false, partial: false, hasChildren: false });
        const sep = Logic.entrySummary({ text: "x", isSeparator: true, enabled: true });
        compare(sep.text, "");
        compare(sep.separator, true);
        const check = Logic.entrySummary({ text: "Mute", buttonType: 1, checkState: 2, enabled: true });
        compare(check.button, "checkbox");
        compare(check.checked, true);
    }

    function test_parseHasOwner() {
        compare(Logic.parseHasOwner("b true\n"), true);
        compare(Logic.parseHasOwner("b false"), false);
        compare(Logic.parseHasOwner("nope"), null);
    }

    function test_isolated() {
        verify(Logic.isolated("1", "unix:path=/a", "unix:path=/b"));
        verify(!Logic.isolated("1", "unix:path=/b", "unix:path=/b"));
        verify(!Logic.isolated("", "unix:path=/a", "unix:path=/b"));
        verify(!Logic.isolated("1", "", "unix:path=/b"));
    }
}
