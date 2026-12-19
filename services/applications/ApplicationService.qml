pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.usage
import "../../core/commandLogic.js" as Commands
import "applicationLogic.js" as Logic

// Installed applications (Quickshell's DesktopEntries, live), search and
// launching.
//
//   - apps: [{ id, name, description, icon, terminal }], most used first.
//   - recent: application ids, last launched first.
//   - search(query): the matching ones, best match first.
//   - iconSource(icon): image URL, "" when there is none.
//   - applicationIcon(name): image URL of the application whose desktop entry best
//     matches a name, "" when there is none.
//   - launch(id): "" or a translation key explaining why not. The process
//     is detached, so "" means it was started, not that it succeeded.
//
//   - runInTerminal(command): the same for an argument array, in the terminal.
//
// Arguments are the array Quickshell parses from the desktop entry; nothing
// is joined into a shell string. Terminal applications run in the setting
// `applications.terminal`, or with "auto" in $TERMINAL or the first known
// terminal found.
//
// Usage counts are local, in $XDG_STATE_HOME/mao-shell/usage.json; the setting
// `usage.enabled` stops collecting them. clearUsage() forgets them, and so
// does UsageService.clear(). Each launch is also counted in UsageService.
//
// IPC: `qs ipc call applications search <query>` (JSON ids), `launch <id>`,
// `clearUsage`, `status`.
Singleton {
    id: root

    readonly property string usagePath: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/mao-shell/usage.json`
    readonly property bool usageEnabled: ConfigService.values.usage?.enabled ?? true
    readonly property string status: d.usageRead && !d.lookupPending ? "ready" : "initializing"
    readonly property string errorString: ""
    readonly property string terminal: d.terminal

    readonly property var apps: Logic.sortByUsage(d.snapshots, d.usage)
    // Application ids by when they were last launched, newest first (the
    // same local usage counts; empty while they are off).
    readonly property var recent: root.usageEnabled ? Logic.recentIds(d.usage) : []
    // Installed system settings applications (desktop category "Settings"),
    // by name: the Control Center opens them (COMPONENT_SPECS.md §21.8).
    readonly property var settingsApps: Logic.settingsApps(d.snapshots)

    function search(query: string): var {
        return Logic.search(root.apps, query);
    }

    function iconSource(icon: string): string {
        if (icon === "")
            return "";
        return icon.startsWith("/") ? `file://${encodeURI(icon).replace(/[?#]/g, encodeURIComponent)}` : Quickshell.iconPath(icon, true);
    }

    function applicationIcon(name: string): string {
        // Reading the list makes bindings follow installed applications.
        if (name === "" || d.entries.length === 0)
            return "";
        return root.iconSource(DesktopEntries.heuristicLookup(name)?.icon ?? "");
    }

    // The name of an application's desktop entry, "" without one.
    function applicationName(name: string): string {
        if (name === "" || d.entries.length === 0)
            return "";
        return DesktopEntries.heuristicLookup(name)?.name ?? "";
    }

    // The id of the desktop entry of a window's appId, "" without one.
    function entryId(appId: string): string {
        if (appId === "" || d.entries.length === 0)
            return "";
        return DesktopEntries.heuristicLookup(appId)?.id ?? "";
    }

    function launch(id: string): string {
        const entry = d.entries.find(e => e.id === id) ?? null;
        if (entry === null)
            return "launcher.error.missing";
        const built = Logic.launchCommand(entry.command, entry.runInTerminal, root.terminal);
        if (built.error !== "")
            return built.error;
        const invalid = Commands.validateCommand(built.command);
        if (invalid !== "") {
            console.warn(log, `"${id}" not launched: ${invalid}`);
            return "launcher.error.command";
        }
        Quickshell.execDetached({
            command: built.command,
            workingDirectory: entry.workingDirectory !== "" ? entry.workingDirectory : (Quickshell.env("HOME") || "/")
        });
        console.debug(log, `launched, terminal: ${entry.runInTerminal}`);
        if (root.usageEnabled && Logic.isId(id)) {
            d.usage = Logic.recordUse(d.usage, id, Date.now());
            d.save();
        }
        UsageService.record("app", id.replace(/\.desktop$/, ""));
        return "";
    }

    function runInTerminal(command: var): string {
        const built = Logic.launchCommand(command, true, root.terminal);
        if (built.error !== "")
            return built.error;
        const invalid = Commands.validateCommand(built.command);
        if (invalid !== "") {
            console.warn(log, `terminal command not started: ${invalid}`);
            return "launcher.error.command";
        }
        Quickshell.execDetached({ command: built.command, workingDirectory: Quickshell.env("HOME") || "/" });
        console.debug(log, "terminal command started");
        return "";
    }

    function clearUsage() {
        d.usage = ({});
        d.save();
    }

    // Clearing the usage statistics clears the launcher's counts too.
    Connections {
        target: UsageService

        function onCleared() {
            root.clearUsage();
        }
    }

    QtObject {
        id: d

        readonly property var entries: DesktopEntries.applications.values.filter(e => !e.noDisplay && e.name !== "")
        readonly property var snapshots: d.entries.map(Logic.snapshot)
        property var usage: ({})
        property bool usageRead: false
        property string terminal: ""
        property bool lookupPending: true

        readonly property var candidates: ConfigService.status === "initializing" ? null
            : Logic.terminalCandidates(ConfigService.values.applications?.terminal ?? "auto", Quickshell.env("TERMINAL") || "")

        onCandidatesChanged: Qt.callLater(d.lookup)

        function lookup() {
            if (d.candidates === null)
                return;
            // Constant script; the names are arguments. Prints the first found.
            terminalRunner.command = ["sh", "-c", "for t in \"$@\"; do if command -v -- \"$t\" >/dev/null 2>&1; then printf %s \"$t\"; exit 0; fi; done", "sh"].concat(d.candidates);
            d.lookupPending = true;
            terminalRunner.run();
        }

        function save() {
            usageFile.setText(Logic.serializeUsage(d.usage));
        }
    }

    CommandRunner {
        id: terminalRunner

        label: "terminal lookup"
        timeoutMs: 5000
        onFinished: result => {
            // The setting changed meanwhile: look again.
            if (terminalRunner.command.slice(4).join("\n") !== (d.candidates ?? []).join("\n")) {
                Qt.callLater(d.lookup);
                return;
            }
            const found = result.outcome === "ok" ? result.stdout.trim() : "";
            d.terminal = (d.candidates ?? []).includes(found) ? found : "";
            d.lookupPending = false;
            if (d.terminal === "")
                console.warn(log, "no terminal found; terminal applications cannot be launched");
            else
                console.info(log, `terminal: ${d.terminal}`);
        }
    }

    FileView {
        id: usageFile

        path: root.usagePath
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (d.usageRead)
                return;
            const parsed = Logic.parseUsage(text());
            if (!parsed.ok)
                console.warn(log, `ignoring invalid usage file ${root.usagePath}`);
            d.usage = parsed.usage;
            d.usageRead = true;
        }
        onLoadFailed: err => {
            if (err !== FileViewError.FileNotFound)
                console.warn(log, `cannot read ${root.usagePath}: ${FileViewError.toString(err)}`);
            d.usageRead = true;
        }
        onSaveFailed: err => console.warn(log, `cannot write ${root.usagePath}: ${FileViewError.toString(err)}`)
    }

    LoggingCategory {
        id: log
        name: "mao.services.applications"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "applications"

        function search(query: string): string {
            return JSON.stringify(root.search(query).map(a => a.id));
        }

        function launch(id: string): string {
            const error = root.launch(id);
            return error === "" ? "ok" : `error: ${error}`;
        }

        function clearUsage(): string {
            root.clearUsage();
            return "ok";
        }

        function status(): string {
            return JSON.stringify({ status: root.status, count: root.apps.length, terminal: root.terminal });
        }
    }
}
