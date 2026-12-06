pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Networking
import QtQuick
import qs.core
import qs.services.config
import "../../core/commandLogic.js" as Commands
import "networkLogic.js" as Logic

// Network state through Quickshell.Networking, whose only backend is
// NetworkManager, and IP addresses through iproute2 (COMPONENT_SPECS.md §14).
// Event-driven, except traffic, which is read from /proc/net/dev only while it
// is consumed.
//
//   - connectivity: "unknown", "none", "portal", "limited" or "full", as
//     NetworkManager reports it.
//   - devices: [{ name, type ("wired" or "wifi"), state, connected }]. state is
//     "unknown", "connecting", "connected", "disconnecting" or "disconnected".
//     Quickshell lists only Ethernet and Wi-Fi devices (no VPN, tun or bridge).
//   - primary: the connection in use, or null: { type, device, name, signal,
//     linkSpeed }. Rule: the first connected device, wired before Wi-Fi, then
//     by interface name. name is the SSID for Wi-Fi; for wired, the profile
//     name when the device has exactly one profile, else the interface name.
//     signal is a percentage (Wi-Fi only) and linkSpeed is in Mb/s (wired only).
//     ipv4 and ipv6 are the device's first global addresses, or null.
//   - wifi: the first Wi-Fi device, or null without one: { device, enabled,
//     hardwareEnabled, state, connected, network (SSID or ""), signal }.
//   - interfaces: [{ name, state, ipv4: ["a.b.c.d/nn"], ipv6: [...] }] for every
//     interface except loopback, VPN and tun ones included, with global
//     addresses only. Read with `ip -j -d address show` when the shell starts and
//     whenever `ip monitor address` reports a change.
//
//   - vpns: [{ name, kind, connected, ipv4 }], the VPN interfaces. State only:
//     no control interface has been verified for them.
//   - traffic: { interface: { rx, tx } } in bytes per second.
//   - wifiNetworks: [{ name, signal, security ("open", "password" or
//     "unsupported"), known, connected, state }]. Scanning needs a consumer.
//   - Requests: setWifiEnabled, connectWifi(name, password), disconnectWifi and
//     forgetWifi. They return "" when sent, else the reason. `request` is the one
//     in progress ({ action, network }, or null) and `failure` the last one that
//     failed ({ action, network, reason }: "password", "lost", "failed" or
//     "timeout"). A password goes only to NetworkManager, over D-Bus: it is
//     never logged or stored here, and IPC has no way to give one.
//   - aliases (setting `network.aliases`): the user's names, which only change
//     what mao-shell shows. displayName(id, original), setAlias(id, name,
//     original) and primaryId.
//   - Consumers (NetworkConsumer): consume(key, traffic, scan).
//
// Status: "ready" with NetworkManager, or "unavailable" when it was not
// running when the shell started (Quickshell picks its backend once, so the
// shell has to restart). If NetworkManager stops later, its devices disappear
// and primary becomes null. addressStatus is "initializing", "ready",
// "unavailable" (no `ip`) or "error" (unexpected output); it does not depend
// on NetworkManager.
//
// IPC: `qs ipc call network snapshot` (JSON), `setWifiEnabled <true|false>`,
// `disconnectWifi <name>`.
Singleton {
    id: root

    readonly property string status: Logic.status(Networking.backend === NetworkBackendType.NetworkManager)
    readonly property string errorString: root.status === "ready" ? "" : "NetworkManager is not available"
    readonly property bool available: root.status === "ready"

    readonly property string connectivity: root.available ? Logic.connectivityName(Networking.connectivity) : "unknown"
    readonly property var details: root.available ? d.devices() : []
    readonly property var devices: root.details.map(x => ({ name: x.name, type: x.type, state: x.state, connected: x.connected }))
    readonly property var primary: Logic.withAddresses(Logic.selectPrimary(root.details), root.interfaces)
    readonly property var interfaces: d.interfaces
    readonly property string addressStatus: monitor.status === "unavailable" || addresses.status === "unavailable" ? "unavailable" : d.addressStatus
    readonly property var wifi: d.wifi(root.details)
    readonly property var vpns: Logic.vpns(root.interfaces)
    readonly property var traffic: d.traffic
    readonly property var wifiNetworks: d.networks.map(n => d.networkSummary(n))
    readonly property var sortedWifi: Logic.sortNetworks(root.wifiNetworks.slice())
    readonly property var request: d.request
    readonly property var failure: d.failure
    readonly property bool trafficActive: Object.values(d.consumers).some(c => c.traffic)
    readonly property bool scanning: Object.values(d.consumers).some(c => c.scan)
    readonly property int trafficInterval: Commands.clampInterval(ConfigService.values.metrics?.intervalMs, 1000, 60000, 2000)

    readonly property var aliases: ConfigService.values.network?.aliases ?? []
    readonly property string primaryId: Logic.primaryId(root.primary)

    function displayName(id: string, original: string): string {
        return Logic.aliasOf(root.aliases, id) || original;
    }

    // Returns "" or the reason it was refused.
    function setAlias(id: string, name: string, original: string): string {
        const next = Logic.withAlias(root.aliases, id, name, original);
        return next === null ? "invalid name" : ConfigService.set("network.aliases", next);
    }

    function newKey(): string {
        d.lastKey += 1;
        return `consumer${d.lastKey}`;
    }

    function consume(key: string, traffic: bool, scan: bool) {
        const next = Object.assign({}, d.consumers);
        if (traffic || scan)
            next[key] = { traffic: traffic, scan: scan };
        else
            delete next[key];
        d.consumers = next;
    }

    function setWifiEnabled(enabled: bool): string {
        if (root.wifi === null)
            return "no Wi-Fi device";
        if (enabled && !root.wifi.hardwareEnabled)
            return "Wi-Fi is disabled by hardware";
        if (d.request !== null)
            return "another request is in progress";
        d.start({ action: enabled ? "enable" : "disable", network: "", value: enabled });
        Networking.wifiEnabled = enabled;
        return "";
    }

    // The password is ignored for open networks, and may be empty for a known one.
    function connectWifi(name: string, password: string): string {
        const net = d.find(name);
        if (net === null)
            return "no such network";
        if (d.request !== null)
            return "another request is in progress";
        const info = d.networkSummary(net);
        const needed = info.security === "password" && (!info.known || password !== "");
        if (!info.known && info.security === "unsupported")
            return "unsupported security";
        if (needed && Logic.passwordProblem(password) !== "")
            return "invalid password";
        d.start({ action: "connect", network: name });
        if (needed)
            net.connectWithPsk(password);
        else
            net.connect();
        return "";
    }

    function disconnectWifi(name: string): string {
        return d.simple("disconnect", name, net => net.connected, net => net.disconnect());
    }

    function forgetWifi(name: string): string {
        return d.simple("forget", name, net => net.known, net => net.forget());
    }

    function clearFailure() {
        d.failure = null;
    }

    // Networking.devices, NetworkDevice.networks and Network.nmSettings are
    // opaque to the linter (UntypedObjectModel, QList<NMSettings*>), and
    // WiredDevice.network has an unqualified type in Quickshell's qmltypes.
    // qmllint disable missing-property unresolved-type
    QtObject {
        id: d

        property var interfaces: []
        property string addressStatus: "initializing"
        // A change arrived while `ip address` was running: read again after it.
        property bool again: false

        property int lastKey: 0
        property var consumers: ({})
        property var counters: null
        property double countersAt: 0
        property var traffic: ({})
        property var request: null
        property double requestAt: 0
        property var failure: null

        readonly property WifiDevice wifiDevice: root.available ? Networking.devices.values.find(dev => dev.type === DeviceType.Wifi) ?? null : null
        readonly property var networks: d.wifiDevice?.networks.values ?? []

        function networkSummary(net: WifiNetwork): var {
            return {
                name: net.name,
                signal: Logic.signalPercent(net.signalStrength),
                security: Logic.securityName(net.security),
                known: net.known,
                connected: net.connected,
                state: Logic.stateName(net.state)
            };
        }

        function find(name: string): WifiNetwork {
            return name === "" ? null : d.networks.find(n => n.name === name) ?? null;
        }

        function start(request: var) {
            d.failure = null;
            d.request = request;
            d.requestAt = Date.now();
            console.debug(log, `${request.action} requested`);
        }

        function simple(action: string, name: string, allowed: var, send: var): string {
            const net = d.find(name);
            if (net === null || !allowed(net))
                return `nothing to ${action}`;
            if (d.request !== null)
                return "another request is in progress";
            d.start({ action: action, network: name });
            send(net);
            return "";
        }

        function settle(reason: string) {
            const request = d.request;
            d.request = null;
            if (reason !== "") {
                d.failure = { action: request.action, network: request.network, reason: reason };
                console.warn(log, `${request.action} failed: ${reason}`);
            } else {
                console.info(log, `${request.action} done`);
            }
        }

        function check() {
            if (d.request === null)
                return;
            const net = d.find(d.request.network);
            const outcome = Logic.outcome(d.request, net === null ? null : d.networkSummary(net), Networking.wifiEnabled, (Date.now() - d.requestAt) / 1000);
            if (outcome !== "")
                d.settle(outcome === "done" ? "" : outcome);
        }

        function readAddresses() {
            if (!addresses.run())
                d.again = addresses.running;
        }

        // Plain objects with what networkLogic needs, read here so bindings
        // follow every property.
        function devices(): var {
            return Networking.devices.values
                .filter(dev => dev.type === DeviceType.Wired || dev.type === DeviceType.Wifi)
                .map(dev => dev.type === DeviceType.Wired ? d.wired(dev) : d.wireless(dev));
        }

        function wired(dev: WiredDevice): var {
            const net = dev.network;
            const profiles = net ? Array.from(net.nmSettings ?? []).map(s => s?.id ?? "") : [];
            return {
                name: dev.name,
                type: "wired",
                state: Logic.stateName(dev.state),
                connected: dev.connected,
                linkSpeed: dev.linkSpeed,
                network: { name: Logic.wiredName(dev.name, profiles), signal: null }
            };
        }

        function wireless(dev: WifiDevice): var {
            const net = dev.networks.values.find(n => n.connected) ?? null;
            return {
                name: dev.name,
                type: "wifi",
                state: Logic.stateName(dev.state),
                connected: dev.connected,
                linkSpeed: 0,
                network: net ? { name: net.name, signal: Logic.signalPercent(net.signalStrength) } : null
            };
        }

        function wifi(details: var): var {
            const dev = details.find(x => x.type === "wifi");
            if (!dev)
                return null;
            return {
                device: dev.name,
                enabled: Networking.wifiEnabled,
                hardwareEnabled: Networking.wifiHardwareEnabled,
                state: dev.state,
                connected: dev.connected,
                network: dev.network?.name ?? "",
                signal: dev.network?.signal ?? null
            };
        }
    }
    // qmllint enable missing-property unresolved-type

    // Requests settle on the state NetworkManager reports.
    Instantiator {
        model: d.networks

        delegate: Connections {
            id: networkWatch

            required property WifiNetwork modelData

            target: networkWatch.modelData

            function onConnectionFailed(reason: int) {
                if (d.request?.action === "connect" && d.request.network === networkWatch.modelData.name)
                    d.settle(Logic.failure(reason));
            }
        }
    }

    Timer {
        interval: 250
        running: d.request !== null
        repeat: true
        onTriggered: d.check()
    }

    Binding {
        target: d.wifiDevice
        when: d.wifiDevice !== null
        property: "scannerEnabled"
        value: root.scanning
    }

    FileView {
        id: netDev

        path: "/proc/net/dev"
        onLoaded: {
            const now = Date.now();
            const sample = Logic.parseCounters(netDev.text());
            d.traffic = Logic.rates(d.counters, sample, (now - d.countersAt) / 1000);
            d.counters = sample;
            d.countersAt = now;
        }
    }

    Timer {
        interval: root.trafficInterval
        running: root.trafficActive
        repeat: true
        triggeredOnStart: true
        onTriggered: netDev.reload()
        onRunningChanged: {
            if (!running) {
                d.counters = null;
                d.traffic = {};
            }
        }
    }

    // Event source for address changes. Each line is one change; reads are
    // coalesced by the debounce timer.
    CommandStream {
        id: monitor

        label: "ip monitor"
        command: ["ip", "monitor", "address"]
        enabled: true
        onStarted: d.readAddresses()
        onLine: debounce.restart()
    }

    Timer {
        id: debounce

        interval: 200
        onTriggered: d.readAddresses()
    }

    CommandRunner {
        id: addresses

        label: "ip address"
        command: ["ip", "-j", "-d", "address", "show"]
        timeoutMs: 5000
        onFinished: result => {
            if (result.outcome === "ok") {
                const parsed = Logic.parseAddresses(result.stdout);
                if (parsed === null) {
                    if (d.addressStatus !== "error")
                        console.warn(log, "unexpected output from ip address");
                    d.addressStatus = "error";
                } else {
                    d.interfaces = parsed;
                    d.addressStatus = "ready";
                    console.debug(log, `addresses read: ${parsed.length} interfaces`);
                }
            }
            if (d.again) {
                d.again = false;
                debounce.restart();
            }
        }
    }

    // Only types and counts are logged: interface, profile and network names
    // and addresses stay out of the logs.
    // The backend is chosen once, so the status never changes afterwards.
    Component.onCompleted: {
        if (root.status === "unavailable")
            console.warn(log, "NetworkManager is not available");
        else
            console.info(log, `status ${root.status}`);
    }
    onPrimaryChanged: console.debug(log, `primary connection: ${root.primary?.type ?? "none"}`)
    onConnectivityChanged: console.debug(log, `connectivity ${root.connectivity}`)

    LoggingCategory {
        id: log
        name: "mao.services.network"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "network"

        function snapshot(): string {
            return JSON.stringify({
                status: root.status,
                connectivity: root.connectivity,
                primary: root.primary,
                wifi: root.wifi,
                devices: root.devices,
                addressStatus: root.addressStatus,
                interfaces: root.interfaces,
                vpns: root.vpns,
                traffic: root.traffic,
                trafficActive: root.trafficActive,
                scanning: root.scanning,
                wifiNetworks: root.sortedWifi,
                request: root.request,
                failure: root.failure
            });
        }

        function setWifiEnabled(enabled: string): string {
            return enabled === "true" || enabled === "false" ? root.setWifiEnabled(enabled === "true") || "ok" : "expected true or false";
        }

        function disconnectWifi(name: string): string {
            return root.disconnectWifi(name) || "ok";
        }
    }
}
