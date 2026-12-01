import QtQuick
import QtTest

// Sanity check for the test runner itself. Real tests live next to the
// area they cover (tests/services/<name>/tst_<logic>.qml).
TestCase {
    name: "Harness"

    function test_runnerExecutesTests() {
        verify(true, "qmltestrunner loads and runs test cases");
    }

    function test_offscreenPlatform() {
        compare(Qt.platform.pluginName, "offscreen", "tests must not open windows on the user's session");
    }
}
