pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Networking
import QtQuick
import qs.core
import "networkLogic.js" as Logic

// Network state through Quickshell.Networking, whose only backend is
// NetworkManager, and IP addresses through iproute2 (COMPONENT_SPECS.md §14).
// Read-only and event-driven; nothing is polled. Connect and disconnect
// requests come with the Phase 4 controls.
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
//     addresses only. Read with `ip -j address show` when the shell starts and
//     whenever `ip monitor address` reports a change.
//
// Status: "ready" with NetworkManager, or "unavailable" when it was not
// running when the shell started (Quickshell picks its backend once, so the
// shell has to restart). If NetworkManager stops later, its devices disappear
// and primary becomes null. addressStatus is "initializing", "ready",
// "unavailable" (no `ip`) or "error" (unexpected output); it does not depend
// on NetworkManager.
//
// IPC: `qs ipc call network snapshot` (JSON).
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
        command: ["ip", "-j", "address", "show"]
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
                interfaces: root.interfaces
            });
        }
    }
}
