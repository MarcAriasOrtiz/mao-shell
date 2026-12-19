pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.config
import "usageLogic.js" as Logic

// Usage statistics (COMPONENT_SPECS.md §33, P5-020): how many times each
// application was launched, each action run and each panel opened, kept only
// on this computer in $XDG_STATE_HOME/mao-shell/statistics.json
// (usageLogic.js). Nothing is ever sent anywhere.
//
//   - record(kind, id): one use, kind "app", "action" or "panel"; nothing is
//     recorded while `usage.enabled` is off. Called by ApplicationService,
//     ActionService and PanelService (this service imports none of them).
//   - top(kind, period, max): [{ id, count }] for "7", "30" or "all".
//   - clear(): forgets everything and emits cleared(), so ApplicationService
//     forgets the launcher's own counts too.
//
// Writes are batched (a few seconds after the last use, and when the shell
// stops). IPC: `qs ipc call usage status`, `top <kind> <period>`, `clear`.
Singleton {
    id: root

    readonly property bool enabled: ConfigService.values.usage?.enabled ?? true
    readonly property string path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/mao-shell/statistics.json`
    readonly property string status: d.read ? "ready" : "initializing"
    // Changes on every record and clear, for bindings that show the counts.
    readonly property int revision: d.revision

    signal cleared()

    function record(kind: string, id: string) {
        if (!root.enabled || !d.read)
            return;
        const next = Logic.record(d.data, kind, id, Logic.dayKey(new Date()));
        if (next === d.data)
            return;
        d.data = next;
        d.revision++;
        saveTimer.restart();
    }

    function top(kind: string, period: string, max: int): var {
        return Logic.top(d.data, kind, period, Logic.dayKey(new Date()), max);
    }

    function clear() {
        d.data = Logic.empty();
        d.revision++;
        saveTimer.stop();
        d.save();
        console.info(log, "statistics cleared");
        root.cleared();
    }

    QtObject {
        id: d

        property var data: Logic.empty()
        property bool read: false
        property int revision: 0

        function save() {
            file.setText(Logic.serialize(d.data));
        }
    }

    Timer {
        id: saveTimer

        interval: 5000
        onTriggered: d.save()
    }

    Component.onDestruction: {
        if (saveTimer.running)
            d.save();
    }

    FileView {
        id: file

        path: root.path
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (d.read)
                return;
            const parsed = Logic.parse(file.text(), Logic.dayKey(new Date()));
            if (!parsed.ok)
                console.warn(log, `ignoring invalid statistics file ${root.path}`);
            d.data = parsed.data;
            d.read = true;
            d.revision++;
        }
        onLoadFailed: err => {
            if (err !== FileViewError.FileNotFound)
                console.warn(log, `cannot read ${root.path}: ${FileViewError.toString(err)}`);
            d.read = true;
        }
        onSaveFailed: err => console.warn(log, `cannot write ${root.path}: ${FileViewError.toString(err)}`)
    }

    IpcHandler {
        target: "usage"

        function status(): string {
            return JSON.stringify({ enabled: root.enabled, status: root.status, days: Object.keys(d.data.days).length });
        }

        function top(kind: string, period: string): string {
            return JSON.stringify(root.top(kind, period, 20));
        }

        function clear(): string {
            root.clear();
            return "ok";
        }

        // Writes now (tests).
        function flush(): string {
            saveTimer.stop();
            d.save();
            return "ok";
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.usage"
        defaultLogLevel: LoggingCategory.Info
    }
}
