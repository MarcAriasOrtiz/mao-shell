import QtQuick
import QtTest
import "../../../modules/launcher/launcherLogic.js" as Logic

TestCase {
    name: "LauncherLogic"

    function test_width() {
        compare(Logic.width(1920, 45), 864);
        compare(Logic.width(1920, undefined), 864);
        compare(Logic.width(1920, 500), 1400);
        compare(Logic.width(1000, 1), 360);
        compare(Logic.width(200, 45), 200);
    }

    function test_rows() {
        compare(Logic.rows(100, 50, 2000), 8);
        compare(Logic.rows(3, 50, 2000), 3);
        compare(Logic.rows(0, 50, 2000), 1);
        compare(Logic.rows(100, 50, 220), 4);
        compare(Logic.rows(100, 50, -5), 1);
    }
}
