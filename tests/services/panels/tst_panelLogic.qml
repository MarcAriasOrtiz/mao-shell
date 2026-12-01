import QtQuick
import QtTest
import "../../../services/panels/panelLogic.js" as Logic

TestCase {
    name: "PanelLogic"

    readonly property var closed: Logic.CLOSED

    function test_openAndClose() {
        const s = Logic.open(closed, "clock", "DP-1", "pinned");
        compare(s, { name: "clock", screen: "DP-1", mode: "pinned" });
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
        verify(Logic.same(closed, { name: "", screen: "", mode: "" }));
        verify(!Logic.same(closed, { name: "a", screen: "", mode: "" }));
    }
}
