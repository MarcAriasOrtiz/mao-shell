import QtQuick
import QtTest
import "../../../services/system/brightnessLogic.js" as Logic

TestCase {
    name: "BrightnessLogic"

    function test_sysfsRoot() {
        compare(Logic.sysfsRoot(""), "/sys");
        compare(Logic.sysfsRoot(undefined), "/sys");
        compare(Logic.sysfsRoot("relative/path"), "/sys");
        compare(Logic.sysfsRoot("/tmp/../etc"), "/sys");
        compare(Logic.sysfsRoot("/tmp/fake/"), "/tmp/fake");
    }

    function test_parseListing() {
        compare(Logic.parseListing(""), []);
        const out = "intel_backlight/brightness:300\nintel_backlight/max_brightness:1200\n"
            + "acpi_video0/brightness:5\nacpi_video0/max_brightness:0\n"
            + "bad name/brightness:1\nbad name/max_brightness:2\n"
            + "half/brightness:3\n";
        compare(Logic.parseListing(out), [{ name: "intel_backlight", value: 300, max: 1200 }]);
        compare(Logic.parseListing("b/brightness:900\nb/max_brightness:100\na/brightness:1\na/max_brightness:10"),
            [{ name: "a", value: 1, max: 10 }, { name: "b", value: 100, max: 100 }]);
    }

    function test_rawValue() {
        compare(Logic.rawValue(0.5, 1200), 600);
        compare(Logic.rawValue(0, 1200), 1);
        compare(Logic.rawValue(-3, 100), 1);
        compare(Logic.rawValue(2, 100), 100);
        compare(Logic.rawValue(0, 1), 0);
        compare(Logic.rawValue("x", 10), 1);
    }

    function test_setCommand() {
        const cmd = Logic.setCommand("intel_backlight", 42);
        compare(cmd[0], "busctl");
        compare(cmd.slice(-5), ["SetBrightness", "ssu", "backlight", "intel_backlight", "42"]);
        verify(Logic.isName("intel_backlight"));
        verify(!Logic.isName("../x"));
        verify(!Logic.isName(""));
    }
}
