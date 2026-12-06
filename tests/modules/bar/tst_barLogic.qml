import QtQuick
import QtTest
import "../../../modules/bar/barLogic.js" as Logic

TestCase {
    name: "BarLogic"

    function test_visibilityMode() {
        compare(Logic.visibilityMode(undefined), { mode: "always", error: "" });
        compare(Logic.visibilityMode("autohide"), { mode: "autohide", error: "" });
        compare(Logic.visibilityMode("hidden"), { mode: "hidden", error: "" });
        for (const bad of ["Always", "", 1, null, "auto"]) {
            const out = Logic.visibilityMode(bad);
            compare(out.mode, "always", `value ${bad}`);
            verify(out.error !== "", `error for ${bad}`);
        }
    }

    function test_shownThickness() {
        compare(Logic.shownThickness("always", false, 30, 3), 30);
        compare(Logic.shownThickness("hidden", true, 30, 3), 0);
        compare(Logic.shownThickness("autohide", false, 30, 3), 3);
        compare(Logic.shownThickness("autohide", true, 30, 3), 30);
    }

    function test_reservedThickness() {
        compare(Logic.reservedThickness("always", 38), 38);
        compare(Logic.reservedThickness("autohide", 38), 0);
        compare(Logic.reservedThickness("hidden", 38), 0);
    }

    function test_place() {
        compare(Logic.place(500, 200, 0, 1000), 400);
        compare(Logic.place(50, 200, 20, 1000), 20);
        compare(Logic.place(990, 200, 0, 1000), 800);
        compare(Logic.place(100, 300, 0, 200), 0);
    }

    function test_cornerRadius() {
        compare(Logic.cornerRadius(38, 38, 30, 30, 16), 16);
        compare(Logic.cornerRadius(0, 38, 30, 30, 16), 0);
        compare(Logic.cornerRadius(38, 38, 0, 30, 16), 0);
        compare(Logic.cornerRadius(19, 38, 30, 30, 16), 8);
        compare(Logic.cornerRadius(3, 30, 30, 30, 16), 1.6);
        compare(Logic.cornerRadius(60, 30, 30, 30, 16), 16);
        compare(Logic.cornerRadius(10, 0, 30, 30, 16), 0);
    }

    function test_bulge() {
        compare(Logic.bulge("subtle", "full"), { amplitude: 7, half: 64, lift: 2 });
        compare(Logic.bulge("strong", "full").amplitude, 13);
        compare(Logic.bulge("off", "full").amplitude, 0);
        compare(Logic.bulge("nope", "full"), Logic.bulge("subtle", "full"));
        compare(Logic.bulge(undefined, "full"), Logic.bulge("subtle", "full"));
        // Nothing moves below the full motion level.
        compare(Logic.bulge("strong", "reduced"), { amplitude: 0, half: 0, lift: 0 });
        compare(Logic.bulge("strong", "off").lift, 0);
    }

    function test_bulgeCenter() {
        compare(Logic.bulgeCenter(500, 20, 1000, 64), 500);
        compare(Logic.bulgeCenter(10, 20, 1000, 64), 84);
        compare(Logic.bulgeCenter(990, 20, 1000, 64), 936);
        verify(isNaN(Logic.bulgeCenter(50, 20, 100, 64)));
        verify(isNaN(Logic.bulgeCenter(NaN, 20, 1000, 64)));
    }
}
