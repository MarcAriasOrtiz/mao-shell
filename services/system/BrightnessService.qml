pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import "brightnessLogic.js" as Logic

// Screen brightness (COMPONENT_SPECS.md §21.6), for backlights the kernel
// exposes under /sys/class/backlight. External monitors without a backlight
// device are not covered.
//
//   - Reading: one fixed grep over the backlight directory, at start and,
//     while something shows the values (acquire/release, as in
//     SystemMetricsService), every 2 s, so keys or other tools are followed.
//   - Writing: logind's Session.SetBrightness through busctl, as the user;
//     no root, no udev rule and no extra tool. Requests made while one is
//     running are merged: only the latest value is sent next.
//   - MAO_SHELL_SYSFS_ROOT (tests) replaces "/sys" for reading only.
//
// status: "initializing", "ready", "unavailable" (no backlight: the
// controls are hidden) or "failed" (the listing could not run).
//
// IPC: `qs ipc call brightness snapshot`, `set <device> <percent>`,
// `acquire <key>`, `release <key>`.
Singleton {
    id: root

    readonly property string sysfsRoot: Logic.sysfsRoot(Quickshell.env("MAO_SHELL_SYSFS_ROOT"))
    readonly property string status: d.status
    readonly property string errorString: d.errorString
    readonly property bool available: root.status === "ready"
    // [{ name, value, max, fraction }], sorted by name.
    readonly property var devices: d.devices.map(x => Object.assign({}, x, { fraction: x.value / x.max }))
    readonly property bool active: Object.keys(d.consumers).length > 0

    function newKey(): string {
        d.lastKey += 1;
        return `consumer${d.lastKey}`;
    }

    function acquire(key: string) {
        if (d.consumers[key])
            return;
        d.consumers = Object.assign({}, d.consumers, { [key]: true });
        list.refresh();
    }

    function release(key: string) {
        if (!d.consumers[key])
            return;
        const next = Object.assign({}, d.consumers);
        delete next[key];
        d.consumers = next;
    }

    // Sets a backlight to `fraction` (0..1). Returns false for an unknown
    // device.
    function set(name: string, fraction: real): bool {
        const device = d.devices.find(x => x.name === name);
        if (!device)
            return false;
        const value = Logic.rawValue(fraction, device.max);
        d.devices = d.devices.map(x => x.name === name ? Object.assign({}, x, { value: value }) : x);
        d.pending = Object.assign({}, d.pending, { [name]: value });
        d.flush();
        return true;
    }

    QtObject {
        id: d

        property string status: "initializing"
        property string errorString: ""
        property var devices: []
        property var consumers: ({})
        property int lastKey: 0
        // { name: raw value } still to send.
        property var pending: ({})
        // Ignore listings that started before the last write ended.
        property int writes: 0

        function flush() {
            if (setter.running)
                return;
            const name = Object.keys(d.pending)[0];
            if (name === undefined)
                return;
            const value = d.pending[name];
            const next = Object.assign({}, d.pending);
            delete next[name];
            d.pending = next;
            setter.command = Logic.setCommand(name, value);
            if (!setter.run()) {
                d.errorString = setter.status === "unavailable" ? "busctl is not available" : "could not run busctl";
                console.warn(log, d.errorString);
                d.pending = ({});
            }
        }
    }

    CommandRunner {
        id: list

        property int startedAt: 0

        function refresh() {
            if (list.running)
                return;
            list.startedAt = d.writes;
            list.run();
        }

        label: "backlight listing"
        command: ["sh", "-c", Logic.LIST_SCRIPT, "sh", root.sysfsRoot]
        timeoutMs: 4000
        onFinished: result => {
            if (result.outcome !== "ok") {
                if (d.status === "initializing") {
                    d.status = "failed";
                    d.errorString = `backlight listing: ${result.outcome}`;
                    console.warn(log, d.errorString);
                }
                return;
            }
            // A write in flight or done meanwhile is newer than this reading.
            if (list.startedAt !== d.writes || setter.running || Object.keys(d.pending).length > 0)
                return;
            const devices = Logic.parseListing(result.stdout);
            if (JSON.stringify(devices) !== JSON.stringify(d.devices))
                d.devices = devices;
            const status = devices.length > 0 ? "ready" : "unavailable";
            if (d.status !== status) {
                d.status = status;
                console.info(log, `backlights: ${devices.length > 0 ? devices.map(x => x.name).join(", ") : "none"}`);
            }
        }
    }

    CommandRunner {
        id: setter

        label: "brightness"
        timeoutMs: 6000
        onFinished: result => {
            d.writes += 1;
            if (result.outcome === "ok") {
                d.errorString = "";
            } else {
                d.errorString = `SetBrightness: ${result.outcome}`;
                console.warn(log, `${d.errorString} ${String(result.stderr ?? "").trim()}`);
                d.pending = ({});
                list.refresh();
                return;
            }
            d.flush();
        }
    }

    Timer {
        interval: 2000
        running: root.active && root.available
        repeat: true
        onTriggered: list.refresh()
    }

    Component.onCompleted: list.refresh()

    LoggingCategory {
        id: log
        name: "mao.services.system"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "brightness"

        function snapshot(): string {
            return JSON.stringify({
                status: root.status,
                errorString: root.errorString,
                active: root.active,
                devices: root.devices
            });
        }

        function set(name: string, percent: int): string {
            return root.set(name, percent / 100) ? "ok" : "unknown device";
        }

        function acquire(key: string): string {
            root.acquire(`ipc:${key}`);
            return "ok";
        }

        function release(key: string): string {
            root.release(`ipc:${key}`);
            return "ok";
        }
    }
}
