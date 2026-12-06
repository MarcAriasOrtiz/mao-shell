pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import qs.core
import qs.services.config
import "powerLogic.js" as Logic

// Battery and power supply (COMPONENT_SPECS.md §21.7), from UPower through
// Quickshell.Services.UPower. Nothing is polled: UPower sends the changes.
//
//   - battery: null without a laptop battery (desktops), so the block hides.
//     Otherwise { percent, state, charging, onBattery, timeToEmpty,
//     timeToFull, count } (powerLogic.js battery()).
//   - runningOnBattery: running on the battery (AC disconnected).
//   - Low battery alerts: one notification through notify-send, to whatever
//     notification daemon the session has, when the level drops to
//     `power.lowPercent` (default 15) and again at `power.criticalPercent`
//     (default 5), while discharging. Charging re-arms them.
//     `power.alerts` (default true) turns them off.
//
// status: "initializing" for the first seconds, then "ready" when UPower
// answers, else "unavailable".
//
// IPC: `qs ipc call power snapshot`.
Singleton {
    id: root

    readonly property string status: UPower.displayDevice?.ready ? "ready" : d.graceOver ? "unavailable" : "initializing"
    readonly property string errorString: root.status === "unavailable" ? "UPower is not available" : ""
    readonly property bool available: root.status === "ready"
    readonly property bool runningOnBattery: root.available && UPower.onBattery
    readonly property var battery: root.available ? Logic.battery(d.batteries(), d.snapshot(UPower.displayDevice), UPower.onBattery) : null
    readonly property string alertLevel: Logic.alertLevel(root.battery, ConfigService.values.power?.lowPercent, ConfigService.values.power?.criticalPercent)
    readonly property bool alerts: ConfigService.values.power?.alerts ?? true

    onAlertLevelChanged: d.alert(root.alertLevel)

    QtObject {
        id: d

        property bool graceOver: false
        property string alerted: "none"

        function snapshot(device: UPowerDevice): var {
            if (!device || !device.ready)
                return null;
            return {
                // Quickshell gives 0..1.
                percent: device.percentage * 100,
                state: Logic.stateName(device.state),
                timeToEmpty: device.timeToEmpty,
                timeToFull: device.timeToFull
            };
        }

        // UntypedObjectModel's values are not in its type information.
        // qmllint disable missing-property
        function batteries(): var {
            return UPower.devices.values.filter(x => x.isLaptopBattery && x.isPresent).map(x => d.snapshot(x)).filter(x => x !== null);
        }
        // qmllint enable missing-property

        function alert(level: string) {
            const previous = d.alerted;
            d.alerted = level;
            if (!root.alerts || !Logic.shouldAlert(previous, level))
                return;
            notifier.command = Logic.alertCommand(level, TranslationService.tr(`power.alert.${level}`),
                TranslationService.tr("power.alert.body", { percent: root.battery?.percent ?? 0 }));
            console.info(log, `battery ${level}: ${root.battery?.percent ?? "?"} %`);
            if (!notifier.run())
                console.warn(log, "could not send the battery alert");
        }
    }

    CommandRunner {
        id: notifier

        label: "battery alert"
        timeoutMs: 5000
    }

    Timer {
        interval: 3000
        running: true
        onTriggered: d.graceOver = true
    }

    LoggingCategory {
        id: log
        name: "mao.services.system"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "power"

        function snapshot(): string {
            return JSON.stringify({
                status: root.status,
                runningOnBattery: root.runningOnBattery,
                battery: root.battery,
                alertLevel: root.alertLevel,
                alerted: d.alerted
            });
        }
    }
}
