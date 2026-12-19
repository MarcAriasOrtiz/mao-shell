pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.usage
import "panelLogic.js" as Logic

// Shared panel state (DESIGN_PATTERNS.md §20): which panel is open, on which
// monitor, and in which mode ("hover" or "pinned"; see panelLogic.js). Bars
// and modules read it and request changes; they never keep their own copy.
//
// A bar panel is named after the widget id that owns it. Surfaces (OverlayHost
// and LateralPanel in components/panels) register their name and have
// priority over a widget with the same id. Only one panel or surface is open
// at a time. An empty screen name means the focused monitor (preferredScreen,
// set by HyprlandService), or the first one.
//
// Subpanels: openSubpanel, closeSubpanel and back (Escape or back arrow).
// Views: showView selects the main view of the open surface or module panel.
// Module panels: registerPanel(name, component, edge, align) (see there).
// Launcher text: openLauncher(text, screen) opens the launcher pinned with
// that text already typed (for example "v " for the clipboard history); the
// launcher takes it with takeLauncherText().
//
// Confirmations: confirm(request) with { title, confirmText, message?, icon?,
// destructive? (default true) } returns an id, or 0 when it is refused (invalid,
// or another one is open). answered(id, accepted) follows exactly once; any
// change of panel or the loss of the monitor answers it with false. It is
// shown by the open surface or module panel, or on its own (modules/dialogs)
// after closing a widget's panel.
//
// IPC: `qs ipc call panels open <name> <screen>`, `close`, `toggle <name>
// <screen>`, `view <name>`, `subpanel <name>`, `back` and `status` (JSON
// { name, screen, mode, view, subpanels, dialog }). A dialog can be cancelled
// (`back`) but not accepted by IPC.
Singleton {
    id: root

    readonly property string status: "ready"
    readonly property string errorString: ""

    readonly property string activeName: d.state.name
    readonly property string activeScreen: d.state.screen
    readonly property string mode: d.state.mode

    readonly property string view: d.state.view
    readonly property var subpanels: d.state.subpanels
    // The pending confirmation, or null.
    readonly property var dialog: d.dialog
    // Whether the open panel shows the dialog itself and stays open: a
    // surface, or a module's bar panel (registerPanel).
    readonly property bool dialogInPanel: root.mode === "pinned" && (root.isSurface(root.activeName) || d.panels[root.activeName] !== undefined)
    property string preferredScreen: ""

    signal answered(id: int, accepted: bool)

    function isSurface(name: string): bool {
        return d.surfaces.includes(name);
    }

    function registerSurface(name: string) {
        if (!Logic.isValidName(name) || d.surfaces.includes(name)) {
            console.warn(log, `cannot register surface "${name}": invalid or duplicate name`);
            return;
        }
        d.surfaces = d.surfaces.concat([name]);
    }

    function unregisterSurface(name: string) {
        root.close(name);
        d.surfaces = d.surfaces.filter(n => n !== name);
    }

    // Bar panels owned by a module rather than a widget (the General
    // Dashboard): drawn by the bars like a widget's panel, from the widget
    // that declares `panelName: <name>`, or else from the middle of the right
    // bar (BarFrame.findHost).
    // `edge`: the bar a module panel grows from when no widget on the monitor
    // opens it ("right" by default; "bottom", "left" or "top"), and `align`
    // where on it ("center" by default; "start", left or top; "end").
    function registerPanel(name: string, component: Component, edge: string, align: string) {
        if (!Logic.isValidName(name) || d.panels[name] !== undefined || root.isSurface(name)) {
            console.warn(log, `cannot register panel "${name}": invalid or duplicate name`);
            return;
        }
        d.panels = Object.assign({}, d.panels, { [name]: component });
        d.panelEdges = Object.assign({}, d.panelEdges, { [name]: ["top", "bottom", "left", "right"].includes(edge) ? edge : "right" });
        d.panelAligns = Object.assign({}, d.panelAligns, { [name]: ["start", "end"].includes(align) ? align : "center" });
    }

    // The bar a module panel grows from without a widget (registerPanel).
    function panelEdge(name: string): string {
        return d.panelEdges[name] ?? "right";
    }

    function panelAlign(name: string): string {
        return d.panelAligns[name] ?? "center";
    }

    function unregisterPanel(name: string) {
        root.close(name);
        const panels = Object.assign({}, d.panels);
        delete panels[name];
        d.panels = panels;
        const edges = Object.assign({}, d.panelEdges);
        delete edges[name];
        d.panelEdges = edges;
        const aligns = Object.assign({}, d.panelAligns);
        delete aligns[name];
        d.panelAligns = aligns;
    }

    // The registered component of a module's panel, or null.
    function panelComponent(name: string): var {
        return d.panels[name] ?? null;
    }

    function showView(view: string) {
        d.apply(Logic.setView(d.state, view), `view ${view}`);
    }

    function openSubpanel(name: string) {
        d.apply(Logic.openSubpanel(d.state, name), `subpanel ${name}`);
    }

    function closeSubpanel(name: string) {
        d.apply(Logic.closeSubpanel(d.state, name), `close subpanel ${name}`);
    }

    function closeSubpanels() {
        d.apply(Logic.closeSubpanels(d.state), "close subpanels");
    }

    // Dialog, then newest subpanel, then the panel.
    function back() {
        if (d.dialog !== null)
            root.answer(d.dialog.id, false);
        else
            d.apply(Logic.back(d.state), "back");
    }

    function confirm(request): int {
        if (d.dialog !== null) {
            console.warn(log, "confirmation refused: another one is open");
            return 0;
        }
        const screen = root.dialogInPanel ? root.activeScreen : root.resolveScreen("");
        const built = Logic.buildDialog(request, d.nextId, screen);
        if (!built.ok) {
            console.warn(log, `confirmation refused: ${built.error}`);
            return 0;
        }
        if (!root.dialogInPanel)
            root.close("");
        d.nextId += 1;
        d.dialog = built.dialog;
        console.debug(log, `confirmation ${built.dialog.id} on "${screen}"`);
        return built.dialog.id;
    }

    function answer(id: int, accepted: bool) {
        if (d.dialog === null || d.dialog.id !== id)
            return;
        d.dialog = null;
        console.debug(log, `confirmation ${id}: ${accepted ? "accepted" : "cancelled"}`);
        root.answered(id, accepted);
    }

    function resolveScreen(screen: string): string {
        if (screen !== "")
            return screen;
        if (root.preferredScreen !== "")
            return root.preferredScreen;
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "";
    }

    function open(name: string, screen: string, mode: string) {
        // Hovering a bar never cancels a pending confirmation.
        if (mode === "hover" && d.dialog !== null)
            return;
        d.apply(Logic.open(d.state, name, root.resolveScreen(screen), mode), `open ${name}`);
    }

    function close(name: string) {
        d.apply(Logic.close(d.state, name), "close");
    }

    function closeHover(name: string) {
        d.apply(Logic.closeHover(d.state, name), `close hover ${name}`);
    }

    function toggle(name: string, screen: string) {
        d.apply(Logic.toggle(d.state, name, root.resolveScreen(screen)), `toggle ${name}`);
    }

    function openLauncher(text: string, screen: string) {
        d.launcherText = text.slice(0, 256);
        // Closed first, so an open launcher is created again with the text.
        root.close("launcher");
        const target = root.resolveScreen(screen);
        Qt.callLater(() => root.open("launcher", target, "pinned"));
    }

    // The text for the launcher's next opening, once.
    function takeLauncherText(): string {
        const text = d.launcherText;
        d.launcherText = "";
        return text;
    }

    function isOpen(name: string, screen: string): bool {
        return d.state.name === name && d.state.screen === screen;
    }

    QtObject {
        id: d

        property var state: Logic.CLOSED
        property var surfaces: []
        property var panels: ({})
        property var panelEdges: ({})
        property var panelAligns: ({})
        property string launcherText: ""
        property var dialog: null
        property int nextId: 1
        property var screenNames: Quickshell.screens.map(s => s.name)
        property var lastScreenNames: []

        onScreenNamesChanged: {
            const before = d.lastScreenNames;
            d.lastScreenNames = d.screenNames;
            if (d.dialog !== null && Logic.screenRemoved(d.dialog.screen, before, d.screenNames))
                root.answer(d.dialog.id, false);
            d.apply(Logic.screensChanged(d.state, before, d.screenNames), "monitor removed");
        }

        function apply(next, reason) {
            if (Logic.same(next, d.state))
                return;
            // Before the change, so the dialog is not shown again elsewhere.
            if (!Logic.samePanel(next, d.state) && d.dialog !== null)
                root.answer(d.dialog.id, false);
            // A panel opened on purpose (pinned), not one a hover peeks at,
            // counts in the usage statistics (P5-020).
            if (next.mode === "pinned" && next.name !== "" && !(d.state.name === next.name && d.state.mode === "pinned"))
                UsageService.record("panel", next.name);
            d.state = next;
            const extra = [next.view].concat(next.subpanels).filter(n => n !== "").join(", ");
            console.debug(log, `${reason}: ${next.name === "" ? "closed" : `${next.name} on "${next.screen}" (${next.mode})`}${extra === "" ? "" : ` [${extra}]`}`);
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.panels"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "panels"

        function open(name: string, screen: string): string {
            if (!Logic.isValidName(name))
                return `error: invalid panel name "${name}"`;
            root.open(name, screen, "pinned");
            return root.activeName === name ? "ok" : "error: not opened";
        }

        function close(): string {
            root.close("");
            return "ok";
        }

        function toggle(name: string, screen: string): string {
            if (!Logic.isValidName(name))
                return `error: invalid panel name "${name}"`;
            root.toggle(name, screen);
            return "ok";
        }

        function view(name: string): string {
            root.showView(name);
            return root.view === name ? "ok" : "error: not shown";
        }

        function subpanel(name: string): string {
            root.openSubpanel(name);
            return root.subpanels.includes(name) ? "ok" : "error: not opened";
        }

        function back(): string {
            root.back();
            return "ok";
        }

        function status(): string {
            return JSON.stringify({
                name: root.activeName,
                screen: root.activeScreen,
                mode: root.mode,
                view: root.view,
                subpanels: root.subpanels,
                dialog: root.dialog !== null ? root.dialog.id : 0
            });
        }
    }
}
