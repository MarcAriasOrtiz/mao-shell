import QtQuick
import QtTest
import "../../../services/bluetooth/bluetoothLogic.js" as Logic

TestCase {
    name: "BluetoothLogic"

    function device(fields) {
        return Object.assign({ address: "02:00:00:00:00:01", name: "Headset", paired: true, connected: false, state: "disconnected" }, fields);
    }

    function test_enums() {
        compare(Logic.adapterStateName(0), "disabled");
        compare(Logic.adapterStateName(1), "enabled");
        compare(Logic.adapterStateName(4), "blocked");
        compare(Logic.adapterStateName(9), "disabled");
        compare(Logic.deviceStateName(1), "connected");
        compare(Logic.deviceStateName(3), "connecting");
        compare(Logic.deviceStateName(undefined), "disconnected");
    }

    function test_deviceType() {
        compare(Logic.deviceType("audio-headset"), "headset");
        compare(Logic.deviceType("input-gaming"), "gamepad");
        compare(Logic.deviceType("input-mouse"), "mouse");
        compare(Logic.deviceType("something-else"), "other");
        compare(Logic.deviceType(""), "other");
        compare(Logic.deviceType(undefined), "other");
    }

    function test_isAddress() {
        verify(Logic.isAddress("F0:09:0D:6E:23:32"));
        verify(Logic.isAddress("f0:09:0d:6e:23:32"));
        verify(!Logic.isAddress("F0:09:0D:6E:23"));
        verify(!Logic.isAddress("F0:09:0D:6E:23:32:11"));
        verify(!Logic.isAddress("hci0; rm"));
        verify(!Logic.isAddress(""));
        verify(!Logic.isAddress(null));
    }

    function test_batteryPercent() {
        compare(Logic.batteryPercent(true, 0.8), 80);
        compare(Logic.batteryPercent(true, 0.355), 36);
        compare(Logic.batteryPercent(true, 1.5), 100);
        compare(Logic.batteryPercent(false, 0.8), null);
        compare(Logic.batteryPercent(true, NaN), null);
    }

    function test_visibleDevices() {
        const list = [
            device({ address: "A", name: "Zeta" }),
            device({ address: "B", name: "Alpha" }),
            device({ address: "C", name: "Mouse", connected: true, state: "connected" }),
            device({ address: "D", name: "Stranger", paired: false }),
            device({ address: "E", name: "Pairing", paired: false, state: "connecting" }),
            null
        ];
        compare(Logic.visibleDevices(list).map(d => d.address), ["C", "B", "E", "A"]);
        compare(Logic.visibleDevices(undefined), []);
    }

    function test_refusal() {
        const on = { enabled: true, state: "enabled" };
        const off = { enabled: false, state: "disabled" };
        const blocked = { enabled: false, state: "blocked" };
        compare(Logic.refusal("enable", null, null), "no Bluetooth adapter");
        compare(Logic.refusal("enable", off, null), "");
        compare(Logic.refusal("disable", on, null), "");
        compare(Logic.refusal("enable", blocked, null), "the adapter is blocked (rfkill)");
        compare(Logic.refusal("disable", blocked, null), "");
        compare(Logic.refusal("connect", off, device()), "Bluetooth is off");
        compare(Logic.refusal("connect", on, null), "no such device");
        compare(Logic.refusal("connect", on, device()), "");
        compare(Logic.refusal("connect", on, device({ paired: false })), "the device is not paired");
        compare(Logic.refusal("connect", on, device({ connected: true })), "already connected or connecting");
        compare(Logic.refusal("connect", on, device({ state: "connecting" })), "already connected or connecting");
        compare(Logic.refusal("disconnect", on, device({ connected: true })), "");
        compare(Logic.refusal("disconnect", on, device()), "not connected");
        compare(Logic.refusal("pair", on, device()), "unknown action \"pair\"");
    }

    function test_status() {
        compare(Logic.status(true, false), "ready");
        compare(Logic.status(true, true), "ready");
        compare(Logic.status(false, false), "initializing");
        compare(Logic.status(false, true), "unavailable");
    }
}
