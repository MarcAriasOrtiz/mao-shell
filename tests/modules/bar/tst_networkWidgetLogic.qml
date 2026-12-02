import QtQuick
import QtTest
import "../../../modules/bar/widgets/networkWidgetLogic.js" as Logic

TestCase {
    name: "NetworkWidgetLogic"

    function test_icon() {
        compare(Logic.icon({ type: "wired" }, null), "ethernet");
        compare(Logic.icon({ type: "wifi" }, {}), "wifi");
        compare(Logic.icon(null, {}), "wifi-off");
        compare(Logic.icon(null, null), "network-off");
    }

    function test_state() {
        compare(Logic.stateKey("unavailable", null, "unknown"), "network.unavailable");
        compare(Logic.stateKey("ready", null, "full"), "network.disconnected");
        compare(Logic.stateKey("ready", {}, "portal"), "network.portal");
        compare(Logic.stateKey("ready", {}, "limited"), "network.limited");
        compare(Logic.stateKey("ready", {}, "unknown"), "network.connected");
        verify(Logic.hasProblem({}, "none"));
        verify(!Logic.hasProblem({}, "unknown"));
        verify(!Logic.hasProblem(null, "none"));
    }

    function test_formats() {
        const en = Qt.locale("en_US");
        compare(Logic.rate(0, en), "0 B/s");
        compare(Logic.rate(12400, en), "12 kB/s");
        compare(Logic.rate(999600, en), "1.0 MB/s");
        compare(Logic.rate(1440000, en), "1.4 MB/s");
        compare(Logic.rate(undefined, en), "");
        compare(Logic.linkSpeed(1000), "1 Gb/s");
        compare(Logic.linkSpeed(100), "100 Mb/s");
        compare(Logic.linkSpeed(0), "");
    }
}
