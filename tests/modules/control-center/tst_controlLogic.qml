import QtQuick
import QtTest
import "../../../modules/control-center/controlLogic.js" as Logic

TestCase {
    name: "ControlLogic"

    function test_ethernet() {
        compare(Logic.ethernet(null), []);
        compare(Logic.ethernet([{ name: "eth0", type: "ethernet", connected: true }, { name: "wlan0", type: "wifi", connected: true },
            { name: "eth1", type: "ethernet" }]), [{ name: "eth0", connected: true }, { name: "eth1", connected: false }]);
    }

    function test_batteryIcon() {
        compare(Logic.batteryIcon(null), "battery");
        compare(Logic.batteryIcon({ charging: true }), "battery-charging");
    }

    function test_batteryDetail() {
        compare(Logic.batteryDetail(null, null).key, "");
        compare(Logic.batteryDetail({ state: "discharging" }, { hours: 1, minutes: 5 }),
            { key: "control.battery.timeLeft", args: { hours: 1, minutes: "05" } });
        compare(Logic.batteryDetail({ state: "charging" }, { hours: 0, minutes: 40 }).key, "control.battery.timeToFull");
        compare(Logic.batteryDetail({ state: "discharging" }, null).key, "control.battery.state.discharging");
        compare(Logic.batteryDetail({ state: "full" }, { hours: 1, minutes: 0 }).key, "control.battery.state.full");
        compare(Logic.batteryDetail({ state: "weird" }, null).key, "control.battery.state.unknown");
    }
}
