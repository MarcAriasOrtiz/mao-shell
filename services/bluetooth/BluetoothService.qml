pragma Singleton

import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import QtQuick
import qs.core
import "bluetoothLogic.js" as Logic
import "pairingLogic.js" as Pairing

// Bluetooth through Quickshell.Bluetooth, which reads BlueZ over the system
// D-Bus (COMPONENT_SPECS.md §15). Event-driven; nothing is polled.
//
//   - adapter: the default adapter, or null: { id, name, enabled, state,
//     discovering, discoverable, pairable }. state is "disabled", "enabled",
//     "enabling", "disabling" or "blocked" (rfkill).
//   - devices: paired or connected devices of that adapter: [{ address, name,
//     type, icon, category, state, connected, paired, trusted, battery }]. type comes
//     from BlueZ's icon ("headset", "gamepad", "mouse", ..., else "other");
//     state is "disconnected", "connecting", "connected" or "disconnecting";
//     battery is a percentage, or null when the device does not report it.
//     Connected devices come first, then by name.
//     category is "audio", "input" or "other".
//   - nearby: discovered devices that can be paired, same fields. BlueZ discovers
//     only while a BluetoothConsumer asks for it (consume(key, scan)).
//   - Requests: setEnabled, connectDevice, disconnectDevice and removeDevice (by
//     address). They return true when sent; the state above changes only when
//     BlueZ reports it. `request` is the one in progress ({ action, address }, or
//     null) and `failure` the last one that failed ({ action, address, reason }).
//     Reasons: "unreachable", "timeout", "blocked", "failed", and for "pair" those
//     of pairingLogic.js.
//   - Pairing: pairDevice(address), then `pairing` is { address, prompt, paired }
//     until its connection ends; paired is true while connecting, and prompt is
//     null or { kind, code } (pairingLogic.js). answerPairing(text)
//     ("yes", "no", a passkey or a PIN) returns false when it is not valid;
//     cancelPairing(). A paired device is trusted and then connected. Needs
//     bluetoothctl (pairingAvailable). Answers are never logged or stored, and IPC
//     cannot pair.
//
// Status: "initializing" for up to 3 s, then "ready" with an adapter, or
// "unavailable" without BlueZ or without an adapter. Quickshell connects to
// BlueZ once, so if BlueZ was not running at startup the shell has to restart.
//
// Device names and addresses are never logged.
//
// IPC: `qs ipc call bluetooth snapshot` (JSON), `setEnabled <true|false>`,
// `connect <address>`, `disconnect <address>`, `cancelPairing`.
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
    readonly property var nearby: root.source ? Logic.nearbyDevices(d.devices(root.source)) : []
    readonly property int connectedCount: root.devices.filter(x => x.connected).length
    // qmllint enable unresolved-type missing-property

    readonly property var request: d.request
    readonly property var failure: d.failure
    readonly property var pairing: d.pairing
    readonly property bool pairingAvailable: lookup.status !== "unavailable"
    readonly property bool scanning: Object.keys(d.consumers).length > 0

    function newKey(): string {
        d.lastKey += 1;
        return `consumer${d.lastKey}`;
    }

    function consume(key: string, scan: bool) {
        const next = Object.assign({}, d.consumers);
        if (scan)
            next[key] = true;
        else
            delete next[key];
        d.consumers = next;
    }

    function clearFailure() {
        d.failure = null;
    }

    // Replaces a request in progress, so Bluetooth can always be turned off.
    function setEnabled(enabled: bool): bool {
        const why = Logic.refusal(enabled ? "enable" : "disable", root.adapter, null);
        if (why !== "") {
            console.warn(log, `setEnabled: ${why}`);
            return false;
        }
        root.cancelPairing();
        d.start(enabled ? "enable" : "disable", "");
        root.source.enabled = enabled;
        console.debug(log, `adapter power request ${enabled}`);
        return true;
    }

    function connectDevice(address: string): bool {
        return d.send("connect", address);
    }

    function disconnectDevice(address: string): bool {
        return d.send("disconnect", address);
    }

    function removeDevice(address: string): bool {
        return d.send("remove", address);
    }

    function pairDevice(address: string): bool {
        if (!root.pairingAvailable) {
            console.warn(log, "pair: bluetoothctl is not installed");
            return false;
        }
        return d.send("pair", address);
    }

    function answerPairing(text: string): bool {
        const reply = Pairing.reply(d.pairing?.prompt, text);
        if (reply === null)
            return false;
        d.pairing = { address: d.pairing.address, prompt: null, paired: d.pairing.paired };
        agent.answer(reply);
        return true;
    }

    function cancelPairing() {
        if (d.pairing === null)
            return;
        agent.stop();
        d.pairing = null;
        console.info(log, "pairing cancelled");
    }

    // qmllint disable unresolved-type missing-property
    QtObject {
        id: d

        property int lastKey: 0
        property var consumers: ({})
        property var request: null
        property double requestAt: 0
        property bool tried: false
        property var failure: null
        property var pairing: null
        // Whether this shell asked BlueZ to discover.
        property bool discovering: false

        function start(action: string, address: string) {
            d.failure = null;
            d.tried = false;
            d.requestAt = Date.now();
            d.request = { action: action, address: address };
        }

        function fail(action: string, address: string, reason: string) {
            d.failure = { action: action, address: address, reason: reason };
            console.warn(log, `${action} failed: ${reason}`);
        }

        function check() {
            const request = d.request;
            if (request === null)
                return;
            const dev = d.find(request.address);
            const info = dev ? d.plain(dev) : null;
            if (info?.state === "connecting")
                d.tried = true;
            const outcome = Logic.outcome({ action: request.action, tried: d.tried }, root.adapter, info, (Date.now() - d.requestAt) / 1000);
            if (outcome === "")
                return;
            d.request = null;
            if (outcome !== "done")
                d.fail(request.action, request.address, outcome);
        }

        function updateDiscovery() {
            const wanted = root.scanning && (root.adapter?.enabled ?? false);
            if (wanted === d.discovering || !root.source) {
                if (!root.source)
                    d.discovering = false;
                return;
            }
            d.discovering = wanted;
            if (wanted || (root.adapter?.enabled ?? false))
                root.source.discovering = wanted;
        }

        function paired() {
            d.pairing = { address: d.pairing.address, prompt: null, paired: true };
            console.info(log, "device paired");
            // The user chose this device: let it reconnect by itself.
            const dev = d.find(d.pairing.address);
            if (dev)
                dev.trusted = true;
        }

        function endPairing(reason: string) {
            const pairing = d.pairing;
            d.pairing = null;
            if (reason !== "")
                d.fail(pairing.paired ? "connect" : "pair", pairing.address, reason);
            else
                console.info(log, "paired device connected");
        }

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
                category: Logic.category(Logic.deviceType(dev.icon)),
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

        function send(action: string, address: string): bool {
            const dev = d.find(address);
            const why = Logic.refusal(action, root.adapter, dev ? d.plain(dev) : null);
            if (why !== "") {
                console.warn(log, `${action}: ${why}`);
                return false;
            }
            if (d.request !== null || d.pairing !== null) {
                console.warn(log, `${action}: another request is in progress`);
                return false;
            }
            if (action === "pair") {
                d.failure = null;
                d.pairing = { address: dev.address, prompt: null, paired: false };
                agent.start(dev.address);
            } else {
                d.start(action, dev.address);
                if (action === "connect")
                    dev.connect();
                else if (action === "disconnect")
                    dev.disconnect();
                else
                    dev.forget();
            }
            console.debug(log, `${action} request sent`);
            return true;
        }
    }
    // qmllint enable unresolved-type missing-property

    PairingAgent {
        id: agent

        onPrompted: prompt => {
            if (d.pairing !== null)
                d.pairing = { address: d.pairing.address, prompt: prompt, paired: d.pairing.paired };
        }
        onPaired: {
            if (d.pairing !== null)
                d.paired();
        }
        onFinished: reason => {
            if (d.pairing !== null)
                d.endPairing(reason);
        }
    }

    // BlueZ gives up on a question after about a minute; this is for a device
    // that never answers.
    Timer {
        interval: 120000
        running: d.pairing !== null
        onTriggered: {
            agent.stop();
            d.endPairing("timeout");
        }
    }

    CommandRunner {
        id: lookup

        label: "bluetoothctl"
        command: ["bluetoothctl", "--version"]
    }

    // Requests settle on the state BlueZ reports.
    Timer {
        interval: 250
        running: d.request !== null
        repeat: true
        onTriggered: d.check()
    }

    Component.onCompleted: lookup.run()
    onDevicesChanged: Qt.callLater(d.check)
    onAdapterChanged: {
        if (d.pairing !== null && !(root.adapter?.enabled ?? false)) {
            agent.stop();
            d.endPairing("failed");
        }
        Qt.callLater(d.check);
        Qt.callLater(d.updateDiscovery);
    }
    onScanningChanged: Qt.callLater(d.updateDiscovery)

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
            return JSON.stringify({ status: root.status, adapter: root.adapter, devices: root.devices,
                nearby: root.nearby, scanning: root.scanning, request: root.request, failure: root.failure, pairing: root.pairing,
                pairingAvailable: root.pairingAvailable });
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

        function cancelPairing(): string {
            root.cancelPairing();
            return "ok";
        }
    }
}
