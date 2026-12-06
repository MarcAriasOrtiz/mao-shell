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

    function test_vpn() {
        const text = JSON.stringify([
            { ifname: "ts0", operstate: "UNKNOWN", linkinfo: { info_kind: "tun", info_data: { type: "tun" } }, addr_info: [{ family: "inet", scope: "global", local: "100.64.0.1", prefixlen: 32 }] },
            { ifname: "wg0", operstate: "DOWN", linkinfo: { info_kind: "wireguard" }, addr_info: [] },
            { ifname: "tap0", operstate: "UP", linkinfo: { info_kind: "tun", info_data: { type: "tap" } }, addr_info: [] },
            { ifname: "eth0", operstate: "UP", addr_info: [] }]);
        compare(Logic.vpns(Logic.parseAddresses(text)), [
            { name: "ts0", kind: "tun", connected: true, ipv4: "100.64.0.1" },
            { name: "wg0", kind: "wireguard", connected: false, ipv4: null }]);
        compare(Logic.vpns(null), []);
    }

    function test_traffic() {
        const text = "Inter-| Receive | Transmit\n face |bytes\n    lo: 10 1 0 0 0 0 0 0 10 1 0 0 0 0 0 0\n  eth0:1000 1 0 0 0 0 0 0 500 1 0 0 0 0 0 0\n";
        const a = Logic.parseCounters(text);
        compare(a, { lo: { rx: 10, tx: 10 }, eth0: { rx: 1000, tx: 500 } });
        compare(Logic.parseCounters("nothing"), null);
        compare(Logic.rates(a, { eth0: { rx: 5000, tx: 1500 } }, 2), { eth0: { rx: 2000, tx: 500 } });
        compare(Logic.rates(a, { eth0: { rx: 0, tx: 0 }, new0: { rx: 1, tx: 1 } }, 2), {});
        compare(Logic.rates(null, a, 2), {});
        compare(Logic.rates(a, null, 2), {});
        compare(Logic.rates(a, a, 0), {});
    }

    function test_wifi() {
        compare([1, 3, 5].map(Logic.securityName), ["password", "password", "password"]);
        compare(Logic.securityName(10), "open");
        compare([0, 2, 6, 11, 99].map(Logic.securityName), ["unsupported", "unsupported", "unsupported", "unsupported", "unsupported"]);
        const n = (name, connected, known, signal) => ({ name: name, connected: connected, known: known, signal: signal });
        compare(Logic.sortNetworks([n("weak", false, false, 10), n("strong", false, false, 90), n("", false, false, 99), n("saved", false, true, 5), n("now", true, true, 1)]).map(x => x.name), ["now", "saved", "strong", "weak"]);
        compare(Logic.passwordProblem("12345678"), "");
        compare(Logic.passwordProblem("a".repeat(63)), "");
        compare(Logic.passwordProblem("a".repeat(64)), "");
        compare(Logic.passwordProblem("z".repeat(64)), "invalid");
        compare(Logic.passwordProblem("short"), "invalid");
        compare(Logic.passwordProblem(""), "invalid");
        compare(Logic.failure(1), "password");
        compare(Logic.failure(5), "lost");
        compare(Logic.failure(77), "failed");
    }

    function test_aliases() {
        const one = Logic.withAlias([], "wired:eth0", "  Casa   fibra ", "Wired connection 1");
        compare(one, [{ id: "wired:eth0", name: "Casa fibra" }]);
        compare(Logic.aliasOf(one, "wired:eth0"), "Casa fibra");
        compare(Logic.aliasOf(one, "wifi:eth0"), "");
        compare(Logic.aliasOf("junk", "x"), "");
        compare(Logic.withAlias(one, "wired:eth0", "Otra", "").length, 1);
        compare(Logic.withAlias(one, "wired:eth0", "", "x"), []);
        compare(Logic.withAlias(one, "wired:eth0", "original", "original"), []);
        compare(Logic.withAlias([null, 3, { id: "vpn:a", name: 1 }], "vpn:t", "T", "t"), [{ id: "vpn:t", name: "T" }]);
        compare(Logic.withAlias([], "other:x", "T", ""), null);
        compare(Logic.withAlias([], "wifi:", "T", ""), null);
        compare(Logic.withAlias([], "wifi:x", "a".repeat(65), ""), null);
        compare(Logic.primaryId({ type: "wifi", name: "Net", device: "wlan0" }), "wifi:Net");
        compare(Logic.primaryId({ type: "wired", name: "Net", device: "eth0" }), "wired:eth0");
        compare(Logic.primaryId(null), "");
    }

    function test_outcome() {
        const off = { connected: false, known: true, state: "disconnected" };
        const going = { connected: false, known: true, state: "connecting" };
        const on = { connected: true, known: true, state: "connected" };
        compare(Logic.outcome({ action: "connect" }, off, true, 5), "");
        compare(Logic.outcome({ action: "connect" }, off, true, 11), "failed");
        compare(Logic.outcome({ action: "connect" }, going, true, 30), "");
        compare(Logic.outcome({ action: "connect" }, going, true, 60), "timeout");
        compare(Logic.outcome({ action: "connect" }, on, true, 1), "done");
        compare(Logic.outcome({ action: "disconnect" }, on, true, 1), "");
        compare(Logic.outcome({ action: "disconnect" }, on, true, 10), "timeout");
        compare(Logic.outcome({ action: "disconnect" }, off, true, 1), "done");
        compare(Logic.outcome({ action: "forget" }, off, true, 1), "");
        compare(Logic.outcome({ action: "forget" }, null, true, 1), "done");
        compare(Logic.outcome({ action: "disable", value: false }, null, true, 1), "");
        compare(Logic.outcome({ action: "disable", value: false }, null, false, 1), "done");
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
