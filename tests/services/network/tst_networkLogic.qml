import QtQuick
import QtTest
import "../../../services/network/networkLogic.js" as Logic

TestCase {
    name: "NetworkLogic"

    function wired(fields) {
        return Object.assign({ name: "eth0", type: "wired", connected: true, linkSpeed: 1000, network: { name: "Office LAN", signal: null } }, fields);
    }

    function wifi(fields) {
        return Object.assign({ name: "wlan0", type: "wifi", connected: true, linkSpeed: 0, network: { name: "HomeNet", signal: 70 } }, fields);
    }

    function test_enums() {
        compare(Logic.connectivityName(4), "full");
        compare(Logic.connectivityName(2), "portal");
        compare(Logic.connectivityName(9), "unknown");
        compare(Logic.stateName(2), "connected");
        compare(Logic.stateName(4), "disconnected");
        compare(Logic.stateName(undefined), "unknown");
        compare(Logic.typeName(1), "wifi");
        compare(Logic.typeName(2), "wired");
        compare(Logic.typeName(-1), "none");
    }

    function test_signalPercent() {
        compare(Logic.signalPercent(0.7), 70);
        compare(Logic.signalPercent(0.555), 56);
        compare(Logic.signalPercent(0), 0);
        compare(Logic.signalPercent(1.4), 100);
        compare(Logic.signalPercent(-0.2), 0);
        compare(Logic.signalPercent(NaN), null);
        compare(Logic.signalPercent(null), null);
        compare(Logic.signalPercent(undefined), null);
    }

    function test_wiredName() {
        compare(Logic.wiredName("eth0", ["Office LAN"]), "Office LAN");
        compare(Logic.wiredName("eth0", ["A", "B"]), "eth0");
        compare(Logic.wiredName("eth0", []), "eth0");
        compare(Logic.wiredName("eth0", ["", null]), "eth0");
        compare(Logic.wiredName("eth0", undefined), "eth0");
    }

    function test_selectPrimary() {
        compare(Logic.selectPrimary([]), null);
        compare(Logic.selectPrimary(undefined), null);
        compare(Logic.selectPrimary([wired({ connected: false }), wifi({ connected: false })]), null);
        compare(Logic.selectPrimary([wifi(), wired()]), { type: "wired", device: "eth0", name: "Office LAN", signal: null, linkSpeed: 1000 });
        compare(Logic.selectPrimary([wifi(), wired({ connected: false })]), { type: "wifi", device: "wlan0", name: "HomeNet", signal: 70, linkSpeed: null });
        compare(Logic.selectPrimary([wired({ name: "eth1" }), wired({ name: "eth0", linkSpeed: 0 })]).device, "eth0");
        compare(Logic.selectPrimary([wired({ linkSpeed: 0 })]).linkSpeed, null);
        compare(Logic.selectPrimary([wifi({ network: null })]), { type: "wifi", device: "wlan0", name: "wlan0", signal: null, linkSpeed: null });
        compare(Logic.selectPrimary([{ name: "tun0", type: "none", connected: true }]), null);
    }

    function test_status() {
        compare(Logic.status(true), "ready");
        compare(Logic.status(false), "unavailable");
    }

    function test_parseAddresses() {
        const text = JSON.stringify([
            { ifname: "lo", operstate: "UNKNOWN", addr_info: [{ family: "inet", local: "127.0.0.1", prefixlen: 8, scope: "host" }] },
            { ifname: "enp6s0", operstate: "UP", addr_info: [
                { family: "inet", local: "192.168.1.46", prefixlen: 24, scope: "global" },
                { family: "inet6", local: "fe80::1", prefixlen: 64, scope: "link" },
                { family: "inet6", local: "2001:db8::2", prefixlen: 64, scope: "global" }] },
            { ifname: "tailscale0", operstate: "UNKNOWN", addr_info: [{ family: "inet", local: "100.64.0.1", prefixlen: 32, scope: "global" }] },
            { ifname: "wlan0", operstate: "DOWN", addr_info: [] },
            { ifname: "bad name", addr_info: [] },
            { ifname: "eth9", addr_info: [{ family: "inet", local: "1.2.3.4; rm", prefixlen: 24, scope: "global" }, { family: "inet", local: "10.0.0.1", prefixlen: 99, scope: "global" }] },
            null
        ]);
        compare(Logic.parseAddresses(text), [
            { name: "enp6s0", state: "up", ipv4: ["192.168.1.46/24"], ipv6: ["2001:db8::2/64"] },
            { name: "tailscale0", state: "unknown", ipv4: ["100.64.0.1/32"], ipv6: [] },
            { name: "wlan0", state: "down", ipv4: [], ipv6: [] },
            { name: "eth9", state: "unknown", ipv4: [], ipv6: [] }
        ]);
        compare(Logic.parseAddresses("[]"), []);
        compare(Logic.parseAddresses("not json"), null);
        compare(Logic.parseAddresses("{}"), null);
        compare(Logic.parseAddresses(""), null);
    }

    function test_withAddresses() {
        const interfaces = [{ name: "eth0", state: "up", ipv4: ["10.9.0.2/24", "10.9.0.3/24"], ipv6: ["2001:db8::2/64"] }];
        const primary = { type: "wired", device: "eth0", name: "Office LAN", signal: null, linkSpeed: 1000 };
        compare(Logic.withAddresses(primary, interfaces), Object.assign({}, primary, { ipv4: "10.9.0.2", ipv6: "2001:db8::2" }));
        compare(Logic.withAddresses(primary, []), Object.assign({}, primary, { ipv4: null, ipv6: null }));
        compare(Logic.withAddresses(null, interfaces), null);
        compare(primary.ipv4, undefined);
    }
}
