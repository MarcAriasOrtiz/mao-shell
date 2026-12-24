import QtQuick
import QtTest
import "../../../modules/control-center/controlLogic.js" as Logic
import "../../../services/config/settingsLogic.js" as Settings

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

    function test_toggles() {
        const empty = Logic.toggles(null);
        compare(empty.map(t => t.id), ["wifi", "bluetooth", "dnd", "keepAwake", "mic", "game"]);
        compare(empty.filter(t => t.available).map(t => t.id), ["dnd", "game"]);
        compare(empty.filter(t => t.on).length, 0);
        const full = Logic.toggles({ wifi: { present: true, enabled: true, hardwareEnabled: true },
            bluetooth: { present: true, enabled: true }, dnd: true, keepAwake: { available: true, active: true },
            mic: { present: true, muted: true }, animations: false });
        compare(full.filter(t => t.on).length, 6);
        compare(full.filter(t => t.available).length, 6);
        compare(full[0].icon, "wifi");
        compare(full[4].icon, "mic-muted");
        const off = Logic.toggles({ wifi: { present: true, enabled: false, hardwareEnabled: false },
            bluetooth: { present: true, enabled: false, blocked: true }, mic: { present: true, muted: false }, animations: true });
        compare(off[0], { id: "wifi", icon: "wifi-off", key: "network.wifi", on: false, available: false });
        compare(off[1].available, false);
        compare(off[1].icon, "bluetooth-off");
        compare(off[4].on, false);
        compare(off[5].on, false);
    }

    function test_settingsShortcuts() {
        for (const s of Logic.SETTINGS_SHORTCUTS)
            verify(Settings.section(s.section) !== null, s.section);
        compare(Logic.SETTINGS_SHORTCUTS.length, 6);
    }

    function test_backend() {
        compare(Logic.backend("audio", true), "PipeWire");
        compare(Logic.backend("bluetooth", true), "BlueZ");
        compare(Logic.backend("network", true), "NetworkManager");
        compare(Logic.backend("audio", false), "");
        compare(Logic.backend("other", true), "");
    }
}
