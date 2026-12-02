import QtQuick
import QtTest
import "../../../services/panels/panelLogic.js" as Logic

TestCase {
    name: "PanelLogic"

    readonly property var closed: Logic.CLOSED

    function test_openAndClose() {
        const s = Logic.open(closed, "clock", "DP-1", "pinned");
        compare(s, { name: "clock", screen: "DP-1", mode: "pinned", view: "", subpanels: [] });
        compare(Logic.close(s), closed);
        compare(Logic.close(s, "other"), s);
        compare(Logic.close(s, "clock"), closed);
    }

    function test_invalidInputIsIgnored() {
        compare(Logic.open(closed, "", "DP-1", "pinned"), closed);
        compare(Logic.open(closed, "clock", "", "pinned"), closed);
        compare(Logic.open(closed, "clock", "DP-1", "modal"), closed);
        compare(Logic.open(closed, "a b", "DP-1", "hover"), closed);
        compare(Logic.open(closed, 42, "DP-1", "hover"), closed);
    }

    function test_hoverNeverReplacesPinned() {
        const pinned = Logic.open(closed, "clock", "DP-1", "pinned");
        compare(Logic.open(pinned, "audio", "DP-1", "hover"), pinned);
        const hover = Logic.open(closed, "audio", "DP-1", "hover");
        compare(Logic.open(hover, "clock", "DP-1", "pinned").mode, "pinned");
        compare(Logic.open(hover, "net", "DP-1", "hover").name, "net");
    }

    function test_closeHover() {
        const hover = Logic.open(closed, "clock", "DP-1", "hover");
        compare(Logic.closeHover(hover, "clock"), closed);
        compare(Logic.closeHover(hover, "audio"), hover);
        const pinned = Logic.open(closed, "clock", "DP-1", "pinned");
        compare(Logic.closeHover(pinned, "clock"), pinned);
    }

    function test_toggle() {
        const pinned = Logic.toggle(closed, "clock", "DP-1");
        compare(pinned.mode, "pinned");
        compare(Logic.toggle(pinned, "clock", "DP-1"), closed);
        compare(Logic.toggle(pinned, "clock", "HDMI-A-1").screen, "HDMI-A-1");
        const hover = Logic.open(closed, "clock", "DP-1", "hover");
        compare(Logic.toggle(hover, "clock", "DP-1").mode, "pinned");
    }

    function test_same() {
        verify(Logic.same(closed, { name: "", screen: "", mode: "", view: "", subpanels: [] }));
        verify(!Logic.same(closed, { name: "a", screen: "", mode: "", view: "", subpanels: [] }));
    }

    function test_subpanels() {
        compare(Logic.openSubpanel(closed, "a"), closed);
        let s = Logic.open(closed, "dash", "DP-1", "pinned");
        s = Logic.openSubpanel(Logic.openSubpanel(s, "a"), "b");
        compare(s.subpanels, ["a", "b"]);
        compare(Logic.openSubpanel(s, "a"), s);
        compare(Logic.openSubpanel(s, "x y"), s);
        s = Logic.openSubpanel(s, "c");
        compare(s.subpanels, ["b", "c"]);
        compare(Logic.closeSubpanel(s, "b").subpanels, ["c"]);
        compare(Logic.closeSubpanels(s).subpanels, []);
        compare(Logic.closeSubpanels(closed), closed);
        s = Logic.back(s);
        compare(s.subpanels, ["b"]);
        s = Logic.back(s);
        compare(s.name, "dash");
        compare(Logic.back(s), closed);
        const hover = Logic.open(closed, "dash", "DP-1", "hover");
        compare(Logic.openSubpanel(hover, "a"), hover);
    }

    function test_view() {
        compare(Logic.setView(closed, "a"), closed);
        let s = Logic.openSubpanel(Logic.open(closed, "dash", "DP-1", "pinned"), "a");
        s = Logic.setView(s, "main");
        compare(s.view, "main");
        compare(s.subpanels, []);
        compare(Logic.open(s, "dash", "DP-1", "pinned"), s);
        compare(Logic.open(s, "dash", "DP-2", "pinned").view, "");
    }

    function test_screenRemoved() {
        const s = Logic.open(closed, "dash", "DP-2", "pinned");
        compare(Logic.screensChanged(s, ["DP-1", "DP-2"], ["DP-1"]), closed);
        compare(Logic.screensChanged(s, ["DP-1", "DP-2"], ["DP-2"]), s);
        compare(Logic.screensChanged(s, [], ["DP-1"]), s);
        compare(Logic.screensChanged(closed, ["DP-1", ""], ["DP-1"]), closed);
    }

    function test_dialog() {
        verify(!Logic.buildDialog(null, 1, "DP-1").ok);
        verify(!Logic.buildDialog({ title: "t" }, 1, "DP-1").ok);
        verify(!Logic.buildDialog({ title: "t", confirmText: "c" }, 1, "").ok);
        const built = Logic.buildDialog({ title: "t", confirmText: "c" }, 1, "DP-1").dialog;
        verify(built.destructive);
        compare(Logic.defaultChoice(built), "cancel");
        compare(Logic.defaultChoice(null), "cancel");
        compare(Logic.defaultChoice(Logic.buildDialog({ title: "t", confirmText: "c", destructive: false }, 1, "DP-1").dialog), "confirm");
        compare(Logic.defaultChoice(Logic.buildDialog({ title: "t", confirmText: "c", destructive: "no" }, 1, "DP-1").dialog), "cancel");
    }
}
