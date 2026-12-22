pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.services.config
import qs.services.panels
import qs.services.screenshot
import Quickshell.Io
import "shortcutLogic.js" as Shortcuts
import "workspaceLogic.js" as Workspaces

// Quickshell.Hyprland's type information references a base type it does not
// ship (PostReloadHook); the linter's import warning for it is suppressed in
// this file only.
// qmllint disable import

// Hyprland-specific integration, kept in one service (AGENTS.md §9):
//   - focusedScreen: name of the focused monitor, "" when unknown;
//   - workspaces per monitor (workspacesFor, workspaceLogic.js) and switching
//     (focusWorkspace); the UI never dispatches to Hyprland itself;
//   - the active window title per monitor (windowTitle);
//   - global shortcuts (shortcutLogic.js), registered with Hyprland's global
//     shortcuts protocol under appid "mao-shell" and bound by the user.
// Everything is event-driven through Quickshell.Hyprland; nothing is polled.
// Without Hyprland (HYPRLAND_INSTANCE_SIGNATURE unset, for example headless
// tests) the status is "unavailable" and nothing is registered.
Singleton {
    id: root

    readonly property bool available: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
    readonly property string status: root.available ? "ready" : "unavailable"
    readonly property string errorString: ""

    // The names of Hyprland's monitors (e.g. HDMI-A-1).
    readonly property var monitorNames: root.available ? Hyprland.monitors.values.map(m => m.name) : []
    readonly property string focusedScreen: root.available ? (Hyprland.focusedMonitor?.name ?? "") : ""

    Binding {
        target: PanelService
        property: "preferredScreen"
        value: root.focusedScreen
    }

    // The custom launcher actions that want a global shortcut (P5-019), set
    // by ActionService: [{ keyword, name }]. Pressing one emits
    // actionShortcut(keyword).
    property var actionShortcuts: []

    // Valid shortcuts; invalid entries are logged and skipped.
    readonly property var shortcuts: Shortcuts.SHORTCUTS.concat(root.actionShortcuts.map(a => ({
        name: `action-${a.keyword}`, description: `Run the action "${a.name}"`, action: "action", panel: "", keyword: a.keyword
    }))).filter(entry => {
        const error = Shortcuts.validate(entry);
        if (error !== "")
            console.warn(log, error);
        return error === "";
    })

    // Plain snapshot of every workspace. Reading the properties here makes the
    // binding follow Hyprland's workspace, window and monitor events.
    readonly property var workspaceSnapshot: root.available ? Hyprland.workspaces.values.map(ws => ({
        id: ws.id,
        name: ws.name,
        monitor: ws.monitor?.name ?? "",
        active: ws.active,
        focused: ws.focused,
        urgent: ws.urgent,
        windows: ws.toplevels.values.length
    })) : []

    // Monitor name -> full name of the special workspace open on it.
    readonly property var activeSpecial: d.activeSpecial

    // The workspace model of one monitor (workspaceLogic.forMonitor).
    function workspacesFor(screen: string, minimum: int): var {
        return Workspaces.forMonitor(root.workspaceSnapshot, screen, root.activeSpecial[screen] ?? "", minimum);
    }

    // Switches `steps` workspaces from the active one among `entries`
    // (workspacesFor), for the mouse wheel; stops at the ends.
    function focusNeighbour(entries: var, steps: int): bool {
        const target = Workspaces.neighbour(entries, steps);
        return target !== null && root.focusWorkspace(target);
    }

    // Switches to a workspace entry from workspacesFor, or toggles a special
    // workspace. Returns false when the target is invalid.
    function focusWorkspace(target): bool {
        if (!root.available)
            return false;
        const command = Workspaces.focusDispatch(target, Hyprland.usingLua);
        if (command === "") {
            console.warn(log, `invalid workspace target ${JSON.stringify(target)}`);
            return false;
        }
        console.debug(log, `focus workspace: ${command}`);
        Hyprland.dispatch(command);
        return true;
    }

    // Focuses the window of a Wayland toplevel (WindowService). False when
    // Hyprland does not know it.
    function focusToplevel(toplevel): bool {
        if (!root.available || !toplevel)
            return false;
        const window = Hyprland.toplevels.values.find(t => t.wayland === toplevel) ?? null;
        const command = Workspaces.focusWindowDispatch(window?.address ?? "", Hyprland.usingLua);
        if (command === "")
            return false;
        Hyprland.dispatch(command);
        return true;
    }

    // The applications on each workspace (workspaceLogic.appsByWorkspace),
    // read only by whoever shows them: a function, so nothing follows
    // window changes while nobody asks.
    function workspaceApps(): var {
        if (!root.available)
            return ({});
        return Workspaces.appsByWorkspace(Hyprland.toplevels.values.map(t => ({
            workspace: t.workspace?.id,
            address: t.address,
            appId: t.wayland?.appId ?? t.lastIpcObject?.class ?? "",
            activated: t.activated
        })));
    }

    // Focuses an application of workspaceApps: its next window when it is
    // already focused (workspaceLogic.nextAddress). False when it has none.
    function focusApp(app: var): bool {
        if (!root.available)
            return false;
        const command = Workspaces.focusWindowDispatch(Workspaces.nextAddress(app), Hyprland.usingLua);
        if (command === "")
            return false;
        Hyprland.dispatch(command);
        return true;
    }

    // Ends the Hyprland session. Only SessionService calls it, after the user
    // has confirmed. False without Hyprland.
    function exitSession(): bool {
        if (!root.available)
            return false;
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit");
        return true;
    }

    // Title of the window last focused on a monitor, while it is on that
    // monitor's visible workspace (or its open special workspace); "" otherwise.
    function windowTitle(screen: string): string {
        const window = d.lastWindows[screen] ?? null;
        const monitor = window?.monitor ?? null;
        const workspace = window?.workspace ?? null;
        if (!window || !monitor || !workspace || monitor.name !== screen)
            return "";
        const visible = workspace === monitor.activeWorkspace || workspace.name === (root.activeSpecial[screen] ?? "");
        return visible ? (window.title ?? "") : "";
    }

    // The shortcut `mao-shell:lock`; LockService locks (qs.services.session
    // imports this module, not the other way round).
    signal lockRequested()
    signal actionShortcut(keyword: string)

    function run(entry) {
        console.debug(log, `shortcut ${Shortcuts.qualifiedName(entry)} on "${root.focusedScreen}"`);
        if (entry.action === "togglePanel")
            PanelService.toggle(entry.panel, root.focusedScreen);
        else if (entry.action === "closePanel")
            PanelService.close("");
        else if (entry.action === "openSettings")
            SettingsService.openSection("", "");
        else if (entry.action === "screenshot")
            ScreenshotService.take("region", 0);
        else if (entry.action === "openScreenshots")
            ScreenshotService.openFolder();
        else if (entry.action === "lock")
            root.lockRequested();
        else if (entry.action === "action")
            root.actionShortcut(entry.keyword);
    }

    QtObject {
        id: d

        property var activeSpecial: ({})
        // Monitor name -> HyprlandToplevel last focused on it.
        property var lastWindows: ({})

        function rememberActiveWindow() {
            const window = Hyprland.activeToplevel;
            const screen = window?.monitor?.name ?? "";
            if (screen === "" || d.lastWindows[screen] === window)
                return;
            const next = Object.assign({}, d.lastWindows);
            next[screen] = window;
            d.lastWindows = next;
        }

        function setSpecial(screen: string, name: string) {
            if ((d.activeSpecial[screen] ?? "") === name)
                return;
            const next = Object.assign({}, d.activeSpecial);
            if (name === "")
                delete next[screen];
            else
                next[screen] = name;
            d.activeSpecial = next;
        }

        // Initial special workspaces, from the monitors' last IPC objects.
        function readSpecials() {
            for (const monitor of Hyprland.monitors.values)
                d.setSpecial(monitor.name, monitor.lastIpcObject?.specialWorkspace?.name ?? "");
        }
    }

    Connections {
        target: root.available ? Hyprland : null

        function onActiveToplevelChanged() {
            d.rememberActiveWindow();
        }

        function onRawEvent(event) {
            if (event.name === "configreloaded")
                BindService.configReloaded();
            if (event.name !== "activespecial")
                return;
            const parsed = Workspaces.parseActiveSpecial(event.data);
            if (parsed)
                d.setSpecial(parsed.monitor, parsed.name);
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.hyprland"
        defaultLogLevel: LoggingCategory.Info
    }

    // The type information shipped for GlobalShortcut misses its base type
    // (PostReloadHook), so the linter cannot resolve it; it works at runtime.
    // qmllint disable unresolved-type required
    Instantiator {
        model: root.available ? root.shortcuts : []

        delegate: GlobalShortcut {
            required property var modelData

            appid: Shortcuts.APP_ID
            name: modelData.name
            description: modelData.description
            onPressed: root.run(modelData)
        }
    }
    // qmllint enable unresolved-type required

    // IPC: `qs ipc call hyprland workspaces <screen>` (JSON model with at
    // least 5 slots), `focus <id>`, `toggleSpecial <name>` and `title <screen>`.
    IpcHandler {
        target: "hyprland"

        function workspaces(screen: string): string {
            return JSON.stringify(root.workspacesFor(screen, 5));
        }

        function focus(id: int): string {
            return root.focusWorkspace({ id: id, special: false }) ? "ok" : "error: invalid or unavailable";
        }

        function toggleSpecial(name: string): string {
            return root.focusWorkspace({ name: `special:${name}`, special: true }) ? "ok" : "error: invalid or unavailable";
        }

        function title(screen: string): string {
            return root.windowTitle(screen);
        }
    }

    Component.onCompleted: {
        if (root.available) {
            d.readSpecials();
            d.rememberActiveWindow();
        }
        console.info(log, root.available ? `ready, ${root.shortcuts.length} global shortcut(s)` : "unavailable (not running under Hyprland)");
    }
}
