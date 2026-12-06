import QtQuick
import QtTest
import "../../../modules/dashboard/dashboardLogic.js" as Logic

TestCase {
    name: "DashboardLogic"

    function test_quickActions() {
        compare(Logic.quickActions({}), []);
        compare(Logic.quickActions(null), []);
        compare(Logic.quickActions({ doNotDisturb: true }), [{ name: "doNotDisturb", icon: "bell-off" }]);
        compare(Logic.quickActions({ lock: true, screenshot: true, doNotDisturb: true, editBars: true, settings: true }).map(a => a.name),
            ["lock", "screenshot", "doNotDisturb", "editBars", "settings"]);
        compare(Logic.quickActions({ settings: true, lock: false }).map(a => a.name), ["settings"]);
    }

    function test_connectedDevices() {
        const list = [
            { name: "A", connected: true }, { name: "B", connected: false }, { name: "C", connected: true },
            { name: "D", connected: true }, { name: "E", connected: true }, null
        ];
        const r = Logic.connectedDevices(list, 3);
        compare(r.shown.map(d => d.name), ["A", "C", "D"]);
        compare(r.more, 1);
        compare(Logic.connectedDevices(undefined, 3), { shown: [], more: 0 });
    }

    function test_address() {
        compare(Logic.address({ ipv4: "192.168.1.10", ipv6: "fe80::1" }), "192.168.1.10");
        compare(Logic.address({ ipv4: null, ipv6: "fe80::1" }), "fe80::1");
        compare(Logic.address(null), "");
    }
}
