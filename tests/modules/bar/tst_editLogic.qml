import QtQuick
import QtTest
import "../../../modules/bar/editLogic.js" as Logic

TestCase {
    name: "EditLogic"

    // A 1000x600 monitor: bars 40 thick, the top one 50.
    readonly property var bars: [
        { edge: "top", x: 0, y: 0, width: 1000, height: 50 },
        { edge: "bottom", x: 0, y: 560, width: 1000, height: 40 },
        { edge: "left", x: 0, y: 50, width: 40, height: 510 },
        { edge: "right", x: 960, y: 50, width: 40, height: 510 }
    ]

    function test_barAt() {
        compare(Logic.barAt(bars, 500, 10, 1.5), "top");
        // Half a thickness into the desktop still counts.
        compare(Logic.barAt(bars, 500, 70, 1.5), "top");
        compare(Logic.barAt(bars, 500, 80, 1.5), "");
        compare(Logic.barAt(bars, 500, 545, 1.5), "bottom");
        compare(Logic.barAt(bars, 55, 300, 1.5), "left");
        compare(Logic.barAt(bars, 945, 300, 1.5), "right");
        compare(Logic.barAt(bars, 500, 300, 1.5), "");
        compare(Logic.barAt([], 1, 1, 1.5), "");
        compare(Logic.barAt(undefined, 1, 1, 1.5), "");
    }

    function test_sectionAt() {
        compare(Logic.sectionAt(10, 900), "start");
        compare(Logic.sectionAt(450, 900), "center");
        compare(Logic.sectionAt(899, 900), "end");
        compare(Logic.sectionAt(950, 900), "end");
        compare(Logic.sectionAt(-5, 900), "start");
        compare(Logic.sectionAt(5, 0), "start");
    }

    function test_dropPoint() {
        const hosts = [{ id: "a", start: 100, size: 40 }, { id: "hidden", start: 140, size: 0 }, { id: "b", start: 150, size: 60 }];
        compare(Logic.dropPoint(hosts, 90, 0), { before: "a", at: 100 });
        compare(Logic.dropPoint(hosts, 125, 0), { before: "b", at: 145 });
        compare(Logic.dropPoint(hosts, 200, 0), { before: "", at: 210 });
        compare(Logic.dropPoint([], 200, 450), { before: "", at: 450 });
    }

    function test_keyAction() {
        const keys = { tab: 1, backtab: 2, left: 3, right: 4, up: 5, down: 6, del: 7, backspace: 8, enter: 9, ret: 10,
            plus: 11, minus: 12, equal: 13, h: 14, a: 15, v: 16, z: 17, escape: 18 };
        compare(Logic.keyAction(1, false, false, keys), { action: "select", arg: 1 });
        compare(Logic.keyAction(1, false, true, keys), { action: "select", arg: -1 });
        compare(Logic.keyAction(2, false, true, keys), { action: "select", arg: -1 });
        compare(Logic.keyAction(3, false, false, keys), { action: "move", arg: -1 });
        compare(Logic.keyAction(6, false, false, keys), { action: "move", arg: 1 });
        compare(Logic.keyAction(5, true, false, keys), { action: "bar", arg: "top" });
        compare(Logic.keyAction(4, true, false, keys), { action: "bar", arg: "right" });
        compare(Logic.keyAction(17, true, false, keys).action, "undo");
        compare(Logic.keyAction(17, false, false, keys).action, "");
        compare(Logic.keyAction(7, false, false, keys).action, "remove");
        compare(Logic.keyAction(8, false, false, keys).action, "remove");
        compare(Logic.keyAction(10, false, false, keys).action, "settings");
        compare(Logic.keyAction(13, false, false, keys), { action: "resize", arg: 1 });
        compare(Logic.keyAction(12, false, false, keys), { action: "resize", arg: -1 });
        compare(Logic.keyAction(14, false, false, keys).action, "hide");
        compare(Logic.keyAction(15, false, false, keys).action, "add");
        compare(Logic.keyAction(16, false, false, keys).action, "visibility");
        compare(Logic.keyAction(18, false, false, keys).action, "done");
        compare(Logic.keyAction(99, false, false, keys).action, "");
    }

    function test_nextVisibility() {
        compare(Logic.nextVisibility("always"), "autohide");
        compare(Logic.nextVisibility("autohide"), "hidden");
        compare(Logic.nextVisibility("hidden"), "always");
        compare(Logic.nextVisibility("nope"), "always");
    }
}
