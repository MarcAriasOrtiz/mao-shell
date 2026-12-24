pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.hyprland
import "hyprlandImportLogic.js" as Logic
import "hyprlandOptionLogic.js" as Options

// The import of Hyprland's settings from a Lua configuration (P5-031 step 5,
// Settings → Import from Hyprland): the options, animations, curves and
// monitors a file sets, beside what Hyprland has now. The file (the user's
// own until another is chosen) is only read, in LuaConfigReader's sandbox.
// Nothing is imported by itself.
//
//   status: "idle", "reading", "ready", "unavailable" (no lua or file) or
//           "noHyprland" (Hyprland did not say which options it has);
//   entries: what was found (hyprlandImportLogic.entries), kept up to date
//            with the configuration and the monitors; errors: the modules
//            that failed; file, chooserError: LuaConfigReader's;
//   read(), chooseFile();
//   importEntries(ids): puts the chosen ones into mao-shell's configuration,
//            all or none; the owners of those settings apply them;
//   tryMonitor(id): puts a display setting on MonitorService's trial, which
//            asks whether to keep it.
// Both return "" or what failed.
//
// IPC: `qs ipc call hyprlandImport read`, `chooseFile`, `entries` (JSON),
// `importEntries <json list of ids>`, `tryMonitor <id>`.
Singleton {
    id: root

    readonly property string status: reader.status !== "ready" ? reader.status : d.status
    readonly property string file: reader.file
    readonly property string chooserError: reader.chooserError
    readonly property var errors: d.found.errors
    readonly property var entries: root.status !== "ready" ? [] : Logic.entries(d.found.calls, {
        names: d.names,
        own: d.own,
        settings: HyprlandOptionService.settings,
        windows: ConfigService.values.windows,
        curves: HyprlandOptionService.curves,
        animation: leaf => HyprlandOptionService.animation(leaf),
        monitors: MonitorService.monitors
    })

    function read() {
        reader.read();
    }

    function chooseFile() {
        reader.choose(TranslationService.tr("settings.hyprlandImport.chooseTitle"));
    }

    function importEntries(ids: var): string {
        const chosen = root.entries.filter(e => Logic.choosable(e) && (ids ?? []).includes(e.id));
        if (chosen.length === 0)
            return "nothing to import";
        const error = ConfigService.setAll(Logic.changesFor(chosen, HyprlandOptionService.settings));
        if (error === "") {
            console.info(log, `${chosen.length} setting(s) imported`);
            refresh.restart();
        }
        return error;
    }

    function tryMonitor(id: string): string {
        const monitor = root.entries.find(e => e.id === id && e.state === "new")?.change?.monitor;
        return monitor ? MonitorService.tryChange(monitor.key, monitor.change) : "nothing to try";
    }

    QtObject {
        id: d

        // "reading", "ready" or "noHyprland", once the file is read.
        property string status: "reading"
        property var found: ({ calls: [], errors: [] })
        // Hyprland's options, and what those of the file have now.
        property var names: []
        property var own: ({})
        // Another file was read meanwhile.
        property bool again: false

        function ask() {
            if (catalogue.running || values.running) {
                d.again = true;
                return;
            }
            d.again = false;
            if (!catalogue.run())
                d.status = "noHyprland";
        }

        function askValues() {
            values.command = Options.readCommand(Logic.optionsOf(d.found.calls, d.names).filter(o => o.known).map(o => o.name));
            if (!values.run())
                d.status = "noHyprland";
        }
    }

    LuaConfigReader {
        id: reader

        mode: "settings"

        onFinished: text => {
            d.status = "reading";
            d.found = Logic.parseCalls(text);
            if (reader.status === "ready")
                d.ask();
        }
    }

    CommandRunner {
        id: catalogue

        label: "hyprland option names"
        command: ["hyprctl", "-j", "descriptions"]
        timeoutMs: 5000

        onFinished: result => {
            const names = result.outcome === "ok" ? Logic.parseNames(result.stdout) : null;
            if (d.again) {
                Qt.callLater(d.ask);
            } else if (names === null) {
                d.status = "noHyprland";
            } else {
                d.names = names;
                Qt.callLater(d.askValues);
            }
        }
    }

    CommandRunner {
        id: values

        label: "hyprland options of the file"
        timeoutMs: 10000

        onFinished: result => {
            const read = result.outcome === "ok" ? Options.parseRead(result.stdout) : null;
            if (d.again) {
                Qt.callLater(d.ask);
                return;
            }
            d.own = read?.options ?? {};
            d.status = read === null ? "noHyprland" : "ready";
            if (read !== null)
                console.info(log, `${root.entries.length} setting(s) in the file, ${root.errors.length} module(s) not read`);
        }
    }

    // What Hyprland has, once the imported settings are applied.
    Timer {
        id: refresh

        interval: 1000
        onTriggered: {
            if (d.status === "ready" && !catalogue.running && !values.running)
                d.askValues();
        }
    }

    LoggingCategory {
        id: log

        name: "mao.services.hyprlandimport"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "hyprlandImport"

        function read(): string {
            root.read();
            return "ok";
        }

        function chooseFile(): string {
            root.chooseFile();
            return "ok";
        }

        function entries(): string {
            return JSON.stringify({ status: root.status, file: root.file, entries: root.entries, errors: root.errors });
        }

        function importEntries(json: string): string {
            let ids = [];
            try {
                ids = JSON.parse(json);
            } catch (e) {
                return "invalid JSON";
            }
            return root.importEntries(ids) || "ok";
        }

        function tryMonitor(id: string): string {
            return root.tryMonitor(id) || "ok";
        }
    }
}
