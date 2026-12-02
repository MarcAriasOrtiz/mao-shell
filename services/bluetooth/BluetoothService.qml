pragma Singleton

import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import QtQuick
import "bluetoothLogic.js" as Logic

// Bluetooth through Quickshell.Bluetooth, which reads BlueZ over the system
// D-Bus (COMPONENT_SPECS.md §15). Event-driven; nothing is polled.
//
//   - adapter: the default adapter, or null: { id, name, enabled, state,
//     discovering, discoverable, pairable }. state is "disabled", "enabled",
//     "enabling", "disabling" or "blocked" (rfkill).
//   - devices: paired or connected devices of that adapter: [{ address, name,
//     type, icon, state, connected, paired, trusted, battery }]. type comes
//     from BlueZ's icon ("headset", "gamepad", "mouse", ..., else "other");
//     state is "disconnected", "connecting", "connected" or "disconnecting";
//     battery is a percentage, or null when the device does not report it.
//     Connected devices come first, then by name.
//   - Requests: setEnabled, connectDevice and disconnectDevice (by address).
//     They return true when sent; the state above changes only when BlueZ
//     reports it. Only paired devices can be connected: pairing, with its
//     agent dialogs, comes in Phase 4.
//
// Status: "initializing" for up to 3 s, then "ready" with an adapter, or
// "unavailable" without BlueZ or without an adapter. Quickshell connects to
// BlueZ once, so if BlueZ was not running at startup the shell has to restart.
//
// Device names and addresses are never logged.
//
// IPC: `qs ipc call bluetooth snapshot` (JSON), `setEnabled <true|false>`,
// `connect <address>`, `disconnect <address>`.
Singleton {
    id: root

    // Quickshell.Bluetooth's qmltypes name some types without their namespace
    // (BluetoothAdapter, BluetoothAdapterState::Enum), and its object models
    // are UntypedObjectModels: both are opaque to the linter.
    // qmllint disable unresolved-type missing-property
    readonly property BluetoothAdapter source: Bluetooth.defaultAdapter
    readonly property string status: Logic.status(root.source !== null, d.graceOver)
    readonly property string errorString: root.status === "unavailable" ? d.unavailableMessage : ""
    readonly property bool available: root.status === "ready"

    readonly property var adapter: root.source ? {
        id: root.source.adapterId,
        name: root.source.name,
        enabled: root.source.enabled,
        state: Logic.adapterStateName(root.source.state),
        discovering: root.source.discovering,
        discoverable: root.source.discoverable,
        pairable: root.source.pairable
    } : null
    readonly property var devices: root.source ? Logic.visibleDevices(d.devices(root.source)) : []
    readonly property int connectedCount: root.devices.filter(x => x.connected).length
    // qmllint enable unresolved-type missing-property

    function setEnabled(enabled: bool): bool {
        const why = Logic.refusal(enabled ? "enable" : "disable", root.adapter, null);
        if (why !== "") {
            console.warn(log, `setEnabled: ${why}`);
            return false;
        }
        root.source.enabled = enabled;
        console.debug(log, `adapter power request ${enabled}`);
        return true;
    }

    function connectDevice(address: string): bool {
        return d.request("connect", address);
    }

    function disconnectDevice(address: string): bool {
        return d.request("disconnect", address);
    }

    // qmllint disable unresolved-type missing-property
    QtObject {
        id: d

        property bool graceOver: false
        readonly property string unavailableMessage: "no Bluetooth adapter (BlueZ not running, or no controller)"

        function devices(adapter: BluetoothAdapter): var {
            return adapter.devices.values.map(dev => d.plain(dev));
        }

        function plain(dev: BluetoothDevice): var {
            return {
                address: dev.address,
                name: dev.name || dev.deviceName || dev.address,
                type: Logic.deviceType(dev.icon),
                icon: dev.icon,
                state: Logic.deviceStateName(dev.state),
                connected: dev.connected,
                paired: dev.paired,
                trusted: dev.trusted,
                battery: Logic.batteryPercent(dev.batteryAvailable, dev.battery)
            };
        }

        function find(address: string): BluetoothDevice {
            if (!root.source || !Logic.isAddress(address))
                return null;
            return root.source.devices.values.find(dev => dev.address.toUpperCase() === address.toUpperCase()) ?? null;
        }

        function request(action: string, address: string): bool {
            const dev = d.find(address);
            const why = Logic.refusal(action, root.adapter, dev ? d.plain(dev) : null);
            if (why !== "") {
                console.warn(log, `${action}: ${why}`);
                return false;
            }
            if (action === "connect")
                dev.connect();
            else
                dev.disconnect();
            console.debug(log, `${action} request sent`);
            return true;
        }
    }
    // qmllint enable unresolved-type missing-property

    Timer {
        interval: 3000
        running: !d.graceOver
        onTriggered: d.graceOver = true
    }

    onSourceChanged: {
        if (root.source)
            d.graceOver = true;
    }

    onStatusChanged: {
        if (root.status === "unavailable")
            console.warn(log, d.unavailableMessage);
        else
            console.info(log, `status ${root.status}`);
    }
    onConnectedCountChanged: console.debug(log, `connected devices: ${root.connectedCount}`)

    LoggingCategory {
        id: log
        name: "mao.services.bluetooth"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "bluetooth"

        function snapshot(): string {
            return JSON.stringify({ status: root.status, adapter: root.adapter, devices: root.devices });
        }

        function setEnabled(enabled: string): string {
            if (enabled !== "true" && enabled !== "false")
                return `error: expected true or false, got "${enabled}"`;
            return root.setEnabled(enabled === "true") ? "ok" : "error: request refused";
        }

        function connect(address: string): string {
            return root.connectDevice(address) ? "ok" : "error: request refused";
        }

        function disconnect(address: string): string {
            return root.disconnectDevice(address) ? "ok" : "error: request refused";
        }
    }
}
