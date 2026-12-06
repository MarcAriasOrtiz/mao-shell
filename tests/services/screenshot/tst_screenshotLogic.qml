import QtQuick
import QtTest
import "../../../services/screenshot/screenshotLogic.js" as Logic

TestCase {
    name: "ScreenshotLogic"

    function test_folder() {
        compare(Logic.folderFor("", "/home/u/Imágenes", "/home/u"), "/home/u/Imágenes/Screenshots");
        compare(Logic.folderFor("", "", "/home/u"), "/home/u/Pictures/Screenshots");
        compare(Logic.folderFor("  ", "relative", "/home/u"), "/home/u/Pictures/Screenshots");
        compare(Logic.folderFor("~/Shots/", "/home/u/Imágenes", "/home/u"), "/home/u/Shots");
        compare(Logic.folderFor("/data/shots", "", "/home/u"), "/data/shots");
        // A setting that is not a usable path is not replaced by the default.
        compare(Logic.folderFor("shots", "/home/u/Imágenes", "/home/u"), "");
        compare(Logic.folderFor("/a\nb", "", "/home/u"), "");
    }

    function test_captureArgs() {
        compare(Logic.captureArgs("region", "/s", true, 400), ["gui", "-p", "/s", "-d", "400", "-c"]);
        compare(Logic.captureArgs("full", "/s", false, 0), ["full", "-p", "/s", "-d", "0"]);
        compare(Logic.captureArgs("full", "/s", false, 99999)[4], "10000");
        compare(Logic.captureArgs("full", "/s", false, -5)[4], "0");
        compare(Logic.captureArgs("region", "-x", false, "x")[4], "0");
        compare(Logic.captureArgs("launch", "/s", true, 0), null);
        compare(Logic.captureArgs("region", "", true, 0), null);
    }

    function test_scriptsTakeArguments() {
        // Paths only reach the scripts as positional arguments.
        verify(Logic.CAPTURE_SCRIPT.indexOf('mkdir -p -- "$1"') === 0);
        verify(Logic.OPEN_SCRIPT.indexOf('exec xdg-open "$1"') > 0);
    }
}
