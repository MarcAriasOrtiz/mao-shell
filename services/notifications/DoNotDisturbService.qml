pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.config
import "dndLogic.js" as Logic

// Do Not Disturb (COMPONENT_SPECS.md §31.2): notifications show no card, and go to the
// history as always. Everything is kept in the settings `notifications.dnd`.
//
//   - reason: "" (off), "manual", "temporary" or "schedule"; active; endsAt (ms
//     since the epoch, 0: until turned off).
//   - turnOn(), turnOnFor(minutes), turnOnUntilTomorrow() (8:00), turnOff() (also
//     skips the rest of the current scheduled period), setScheduled(bool),
//     toggleException(appName).
//   - silences(urgency, appName): critical notifications (allowCritical) and the
//     excepted applications still show theirs.
//
// The clock is checked every 15 s, only while something is timed.
//
// IPC: `qs ipc call doNotDisturb status` (JSON), `set <on|off|minutes>`.
Singleton {
    id: root

    readonly property var settings: ConfigService.values.notifications?.dnd ?? ({})
    readonly property string reason: Logic.reason(root.settings, d.now)
    readonly property bool active: root.reason !== ""
    readonly property real endsAt: Logic.endsAt(root.settings, d.now)

    function turnOn() {
        d.set("enabled", true);
    }

    function turnOnFor(minutes: int) {
        d.set("enabled", false);
        d.set("until", Date.now() + Math.min(Math.max(1, minutes), 7 * 1440) * 60000);
    }

    function turnOnUntilTomorrow() {
        d.set("enabled", false);
        d.set("until", Logic.tomorrow(Date.now()));
    }

    function turnOff() {
        d.set("enabled", false);
        d.set("until", 0);
        d.set("skipUntil", Logic.scheduleEnd(root.settings, Date.now()));
    }

    function setScheduled(scheduled: bool) {
        d.set("skipUntil", 0);
        d.set("scheduled", scheduled);
    }

    function isException(appName: string): bool {
        return (root.settings.exceptions ?? []).includes(appName);
    }

    function toggleException(appName: string) {
        if (appName !== "")
            d.set("exceptions", Logic.toggled(root.settings.exceptions, appName));
    }

    function silences(urgency: string, appName: string): bool {
        return Logic.silences(root.settings, root.active, urgency, appName);
    }

    QtObject {
        id: d

        property double now: Date.now()

        function set(key: string, value: var) {
            const error = ConfigService.set(`notifications.dnd.${key}`, value);
            if (error !== "")
                console.warn(log, `cannot save ${key}: ${error}`);
            d.now = Date.now();
        }
    }

    Timer {
        interval: 15000
        running: (root.settings.scheduled ?? false) || (root.settings.until ?? 0) > d.now
        repeat: true
        triggeredOnStart: true
        onTriggered: d.now = Date.now()
    }

    onReasonChanged: console.info(log, root.active ? `on (${root.reason})` : "off")

    LoggingCategory {
        id: log
        name: "mao.services.notifications"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "doNotDisturb"

        function status(): string {
            return JSON.stringify({ active: root.active, reason: root.reason, endsAt: root.endsAt });
        }

        function set(value: string): string {
            if (value === "on")
                root.turnOn();
            else if (value === "off")
                root.turnOff();
            else if (/^[1-9]\d{0,4}$/.test(value))
                root.turnOnFor(Number(value));
            else
                return "error: expected on, off or minutes";
            return "ok";
        }
    }
}
