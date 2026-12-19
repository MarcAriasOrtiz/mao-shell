pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.audio
import qs.services.bluetooth
import qs.services.clipboard
import qs.services.config
import qs.services.hyprland
import qs.services.network
import qs.services.notifications
import qs.services.panels
import qs.services.session
import qs.services.usage
import qs.services.wallpaper
import "../../core/commandLogic.js" as Commands
import "actionLogic.js" as Logic
import "applicationLogic.js" as AppLogic

// Actions (COMPONENT_SPECS.md §19.8, §19.9): runs mao-shell's own actions
// (the launcher's quick actions, P5-019 moved them here) and the user's
// custom actions from `launcher.actions` (actionLogic.js).
//
//   - runBuiltin(id): one mao-shell action ("dnd:on", "session:reboot",
//     "profile:glass", "palette:intense", "lock"...), through its service.
//     Returns "" or a translation key. runQuick(id) is the same for a quick
//     action the user chose, counted in UsageService.
//   - actions: the valid custom actions; invalid ones are logged when the
//     configuration changes and never run.
//   - run(keyword): runs a custom action, after a confirmation when it asks
//     for one. Its steps run in order: an application (ApplicationService),
//     not opened again while it has a window (WindowService), a mao-shell
//     action (runBuiltin), a command (an argument list, detached,
//     no shell, from the home folder) or a file, folder or address
//     (xdg-open). A failing step is logged and the next one runs.
//   - search(query, max): the actions for a launcher query.
//
// Global shortcuts `mao-shell:action-<keyword>` for the actions that ask for
// one, through HyprlandService. IPC: `qs ipc call actions list`, `run <keyword>`.
Singleton {
    id: root

    readonly property var actions: d.parsed.actions

    // "activity:<name>": ActivityService switches (it imports this service,
    // not the other way round).
    signal activityRequested(name: string)
    readonly property string status: "ready"
    readonly property string home: Quickshell.env("HOME") || "/"

    function find(keyword: string): var {
        return root.actions.find(a => a.keyword === keyword) ?? null;
    }

    function search(query: string, max: int): var {
        return Logic.search(root.actions, query, max);
    }

    function run(keyword: string): string {
        const action = root.find(keyword);
        if (action === null) {
            console.warn(log, `no action "${keyword}"`);
            return "actions.error.missing";
        }
        if (!action.confirm) {
            d.runSteps(action);
            return "";
        }
        const id = PanelService.confirm({
            title: TranslationService.tr("actions.confirm.title", { name: action.name }),
            message: action.description,
            confirmText: TranslationService.tr("actions.confirm.run"),
            icon: action.icon,
            destructive: false
        });
        if (id === 0)
            return "actions.error.busy";
        d.pending[id] = action.keyword;
        return "";
    }

    // A quick action chosen by the user (the launcher): counted in the usage
    // statistics, then run. Steps of custom actions use runBuiltin and are
    // not counted on their own.
    function runQuick(id: string): string {
        const error = root.runBuiltin(id);
        if (error === "")
            UsageService.record("action", id);
        return error;
    }

    function runBuiltin(id: string): string {
        if (!Logic.validAction(id) && id !== "clipboard:clear")
            return "launcher.action.failed";
        const a = Logic.parseAction(id);
        if (a.kind === "clipboard") {
            if (a.target === "clear")
                return ClipboardService.requestClear();
            return SettingsService.apply("clipboard.recording", a.target === "resume");
        }
        if (a.kind === "session")
            return SessionService.request(a.target) ? "" : "launcher.action.failed";
        if (a.kind === "lock")
            return LockService.lock() ? "" : "launcher.action.failed";
        if (a.kind === "dnd") {
            if (a.target === "on")
                DoNotDisturbService.turnOn();
            else
                DoNotDisturbService.turnOff();
            return "";
        }
        if (a.kind === "bluetooth")
            return BluetoothService.setEnabled(a.target === "on") ? "" : "launcher.action.failed";
        if (a.kind === "bt-connect")
            return BluetoothService.connectDevice(a.target) ? "" : "launcher.action.failed";
        if (a.kind === "bt-disconnect")
            return BluetoothService.disconnectDevice(a.target) ? "" : "launcher.action.failed";
        if (a.kind === "wifi")
            return NetworkService.setWifiEnabled(a.target === "on");
        if (a.kind === "sink" || a.kind === "source")
            return AudioService.setDefault(a.kind, a.target) ? "" : "launcher.action.failed";
        if (a.kind === "profile")
            return SettingsService.apply("appearance.profile", a.target);
        if (a.kind === "palette")
            return PaletteService.choose(a.target);
        if (a.kind === "activity") {
            root.activityRequested(a.target);
            return "";
        }
        if (a.target === "settings") {
            SettingsService.openSection("", "");
        } else if (a.target === "control") {
            PanelService.open("dashboard", "", "pinned");
            PanelService.showView("control");
        } else if (a.kind === "open") {
            PanelService.open(a.target, "", "pinned");
        }
        return "";
    }

    QtObject {
        id: d

        readonly property var parsed: Logic.normalize(ConfigService.values.launcher?.actions)
        // Confirmation id -> keyword.
        property var pending: ({})

        onParsedChanged: {
            for (const error of d.parsed.errors)
                console.warn(log, `launcher.actions: ${error}, ignored`);
        }

        function runSteps(action) {
            console.info(log, `running "${action.keyword}", ${action.steps.length} step(s)`);
            UsageService.record("action", `custom:${action.keyword}`);
            action.steps.forEach((step, i) => {
                const error = d.runStep(step);
                if (error !== "")
                    console.warn(log, `"${action.keyword}" step ${i + 1} (${step.type}) failed: ${error}`);
            });
        }

        function runStep(step): string {
            // An application that already has a window is not opened again.
            if (step.type === "app") {
                const windows = WindowService.windows.map(w => ({ appId: w.appId, entryId: ApplicationService.entryId(w.appId) }));
                if (AppLogic.isOpen(step.id, windows)) {
                    console.info(log, `"${step.id}" already open, not launched again`);
                    return "";
                }
                return ApplicationService.launch(step.id);
            }
            if (step.type === "action")
                return root.runBuiltin(step.id);
            if (step.type === "command") {
                const invalid = Commands.validateCommand(step.command);
                if (invalid !== "")
                    return invalid;
                Quickshell.execDetached({ command: step.command, workingDirectory: root.home });
                return "";
            }
            if (!Logic.validTarget(step.target))
                return "invalid target";
            Quickshell.execDetached({ command: ["xdg-open", Logic.expandTarget(step.target, root.home)], workingDirectory: root.home });
            return "";
        }
    }

    Connections {
        target: PanelService

        function onAnswered(id: int, accepted: bool) {
            const keyword = d.pending[id];
            if (keyword === undefined)
                return;
            delete d.pending[id];
            const action = root.find(keyword);
            if (accepted && action !== null)
                d.runSteps(action);
            else
                console.info(log, `"${keyword}" cancelled`);
        }
    }

    // The global shortcuts of the actions that want one.
    Binding {
        target: HyprlandService
        property: "actionShortcuts"
        value: root.actions.filter(a => a.shortcut).map(a => ({ keyword: a.keyword, name: a.name }))
    }

    Connections {
        target: HyprlandService

        function onActionShortcut(keyword: string) {
            root.run(keyword);
        }
    }

    IpcHandler {
        target: "actions"

        function list(): string {
            return JSON.stringify(root.actions);
        }

        function run(keyword: string): string {
            const error = root.run(keyword);
            return error === "" ? "ok" : error;
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.actions"
        defaultLogLevel: LoggingCategory.Info
    }
}
