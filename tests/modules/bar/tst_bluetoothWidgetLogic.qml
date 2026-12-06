import QtQuick
import QtTest
import "../../../modules/bar/widgets/bluetoothWidgetLogic.js" as Logic
import "../../../services/bluetooth/bluetoothLogic.js" as Devices

TestCase {
    name: "BluetoothWidgetLogic"

    readonly property var on: ({ enabled: true, state: "enabled" })
    readonly property var off: ({ enabled: false, state: "disabled" })

    function test_icon() {
        compare(Logic.icon(null, 0), "bluetooth-off");
        compare(Logic.icon(off, 0), "bluetooth-off");
        compare(Logic.icon(on, 0), "bluetooth");
        compare(Logic.icon(on, 2), "bluetooth-connected");
        compare(Logic.deviceIcon("headset"), "headphones");
        compare(Logic.deviceIcon("toaster"), "device");
        compare(Logic.typeKey("mouse"), "bluetooth.type.mouse");
        compare(Logic.typeKey("toaster"), "bluetooth.type.other");
    }

    function test_state() {
        compare(Logic.stateKey("initializing", null, 0), "bluetooth.starting");
        compare(Logic.stateKey("unavailable", null, 0), "bluetooth.unavailable");
        compare(Logic.stateKey("ready", { enabled: false, state: "blocked" }, 0), "bluetooth.blocked");
        compare(Logic.stateKey("ready", off, 0), "bluetooth.off");
        compare(Logic.stateKey("ready", on, 0), "bluetooth.on");
        compare(Logic.stateKey("ready", on, 1), "bluetooth.connected");
    }

    function test_device() {
        compare(Logic.deviceKey(null), "bluetooth.gone");
        compare(Logic.deviceKey({ state: "connecting", paired: true }), "bluetooth.device.connecting");
        compare(Logic.deviceKey({ state: "disconnected", paired: true }), "bluetooth.device.disconnected");
        compare(Logic.deviceKey({ state: "disconnected", paired: false }), "bluetooth.device.new");
    }

    function test_rows() {
        const rows = Logic.rows([{ name: "a", category: "other" }, { name: "b", category: "audio" }, { name: "c", category: "audio" }], Devices.byCategory);
        compare(rows.map(r => [r.device.name, r.header]), [["b", "audio"], ["c", ""], ["a", "other"]]);
        compare(Logic.rows([], Devices.byCategory), []);
    }
}
