pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.config
import qs.services.panels
import "../config/barSettingsLogic.js" as BarLogic

// Desktop Edit Mode (COMPONENT_SPECS.md §6.3): whether the bars are being
// edited, the selected widget, and every edit, made through
// SettingsService.editWidget so it is checked and saved at once like the
// settings window's Bars section.
//
//   - enter(), leave(), toggle(); active. Entering closes the open panel
//     and keeps the focused monitor as `screen`, where the edit panel and
//     the keyboard are. Leaving clears the selection and the undo.
//   - selected: { edge, id, type } or null; select(edge, id),
//     selectNext(step) (Tab order: barSettingsLogic.selectionOrder).
//   - place(edge, id, toEdge, section, before): drag-and-drop; move(step),
//     moveToBar(toEdge), hide(), resize(steps), remove() for the selected
//     widget; add(edge, type), unhide(edge, id), setVisibility(edge, mode).
//     Each returns "" or a translation key, also kept in `message` for a
//     few seconds.
//   - remove() keeps the widget for `undo()` for UNDO_MS; undoLabel is its
//     type, "" when there is nothing to undo.
//   - openSettings(): leaves edit mode and opens Settings → Bars.
//
// IPC: `qs ipc call editmode enter`, `leave`, `toggle`, `status`,
// `select <edge> <id>`, `place <edge> <id> <bar> <section> <before>`,
// `remove`, `undo`.
Singleton {
    id: root

    readonly property int undoMs: 8000
    readonly property int messageMs: 4000

    readonly property bool active: d.active
    readonly property string screen: d.screen
    readonly property var selected: {
        const order = BarLogic.selectionOrder(ConfigService.values.bars);
        return order.find(w => w.edge === d.edge && w.id === d.id) ?? null;
    }
    readonly property string message: d.message
    readonly property string undoLabel: d.undo === null ? "" : String(d.undo.item.type)

    function enter() {
        if (d.active)
            return;
        d.screen = PanelService.resolveScreen("");
        if (PanelService.activeName !== "")
            PanelService.close(PanelService.activeName);
        d.active = true;
        console.info(log, "edit mode on");
    }

    function leave() {
        if (!d.active)
            return;
        d.active = false;
        d.edge = "";
        d.id = "";
        d.undo = null;
        d.message = "";
        console.info(log, "edit mode off");
    }

    function toggle() {
        if (d.active)
            root.leave();
        else
            root.enter();
    }

    function select(edge: string, id: string): bool {
        if (!BarLogic.selectionOrder(ConfigService.values.bars).some(w => w.edge === edge && w.id === id))
            return false;
        d.edge = edge;
        d.id = id;
        return true;
    }

    // The next (1) or previous (-1) widget, wrapping around.
    function selectNext(step: int) {
        const order = BarLogic.selectionOrder(ConfigService.values.bars);
        if (order.length === 0)
            return;
        const i = order.findIndex(w => w.edge === d.edge && w.id === d.id);
        const next = order[i < 0 ? (step > 0 ? 0 : order.length - 1) : (i + step + order.length) % order.length];
        d.edge = next.edge;
        d.id = next.id;
    }

    function place(edge: string, id: string, toEdge: string, section: string, before: string): string {
        const error = d.edit(edge, "place", id, { bar: toEdge, section: section, before: before });
        if (error === "" && d.edge === edge && d.id === id)
            d.edge = toEdge;
        return error;
    }

    function move(step: int): string {
        const s = root.selected;
        return s === null ? "edit.error.none" : d.edit(s.edge, "move", s.id, step);
    }

    function moveToBar(toEdge: string): string {
        const s = root.selected;
        if (s === null)
            return "edit.error.none";
        if (toEdge === s.edge)
            return "";
        const error = d.edit(s.edge, "bar", s.id, toEdge);
        if (error === "")
            d.edge = toEdge;
        return error;
    }

    function hide(): string {
        const s = root.selected;
        if (s === null)
            return "edit.error.none";
        const error = d.edit(s.edge, "shown", s.id, false);
        if (error === "")
            d.id = "";
        return error;
    }

    function unhide(edge: string, id: string): string {
        const error = d.edit(edge, "shown", id, true);
        if (error === "")
            root.select(edge, id);
        return error;
    }

    // Grows (steps > 0) or shrinks the selected widget by its size step.
    function resize(steps: int): string {
        const s = root.selected;
        const size = s === null ? null : BarLogic.sizeOption(s.type);
        if (size === null)
            return s === null ? "edit.error.none" : "edit.error.noSize";
        const row = BarLogic.entries(ConfigService.values.bars, s.edge).find(w => w.id === s.id);
        const current = Number(row?.settings?.[size.key] ?? size.min);
        const value = Math.max(size.min, Math.min(size.max, current + steps * size.step));
        return value === current ? "" : d.edit(s.edge, "option", s.id, { key: size.key, value: value });
    }

    function remove(): string {
        const s = root.selected;
        if (s === null)
            return "edit.error.none";
        const removed = BarLogic.itemAt(ConfigService.values.bars, s.edge, s.id);
        // The widget after it is selected next.
        const order = BarLogic.selectionOrder(ConfigService.values.bars);
        const next = order.length > 1 ? order[(order.findIndex(w => w.edge === s.edge && w.id === s.id) + 1) % order.length] : null;
        const error = d.edit(s.edge, "remove", s.id, null);
        if (error !== "")
            return error;
        d.undo = { edge: s.edge, item: removed.item, index: removed.index };
        undoTimer.restart();
        d.edge = next?.edge ?? "";
        d.id = next?.id ?? "";
        return "";
    }

    function undo(): string {
        if (d.undo === null)
            return "edit.error.nothingToUndo";
        const u = d.undo;
        const error = d.edit(u.edge, "insert", "", { item: u.item, index: u.index });
        if (error !== "")
            return error;
        d.undo = null;
        undoTimer.stop();
        root.select(u.edge, String(u.item.id));
        return "";
    }

    function add(edge: string, type: string): string {
        const before = new Set(BarLogic.entries(ConfigService.values.bars, edge).map(w => w.id));
        const error = d.edit(edge, "add", type, null);
        if (error === "") {
            const added = BarLogic.entries(ConfigService.values.bars, edge).find(w => !before.has(w.id));
            if (added !== undefined)
                root.select(edge, added.id);
        }
        return error;
    }

    function setVisibility(edge: string, mode: string): string {
        return d.report(SettingsService.apply(`bars.${edge}.visibility`, mode));
    }

    function openSettings() {
        const type = root.selected === null ? "" : (BarLogic.entries(ConfigService.values.bars, root.selected.edge).find(e => e.id === root.selected.id)?.type ?? "");
        root.leave();
        // The widget's own section when it has options, else Bars.
        const section = SettingsService.sectionForWidget(type);
        SettingsService.openSection(section, "");
    }

    QtObject {
        id: d

        property bool active: false
        property string screen: ""
        property string edge: ""
        property string id: ""
        property string message: ""
        // { edge, item, index } of the last removed widget, or null.
        property var undo: null

        function edit(edge: string, op: string, id: string, arg: var): string {
            if (!d.active)
                return d.report("edit.error.inactive");
            return d.report(SettingsService.editWidget(edge, op, id, arg));
        }

        function report(error: string): string {
            d.message = error;
            if (error !== "")
                messageTimer.restart();
            return error;
        }
    }

    Timer {
        id: undoTimer

        interval: root.undoMs
        onTriggered: d.undo = null
    }

    Timer {
        id: messageTimer

        interval: root.messageMs
        onTriggered: d.message = ""
    }

    LoggingCategory {
        id: log
        name: "mao.services.editmode"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "editmode"

        function enter(): string {
            root.enter();
            return "ok";
        }

        function leave(): string {
            root.leave();
            return "ok";
        }

        function toggle(): string {
            root.toggle();
            return root.active ? "on" : "off";
        }

        function status(): string {
            return JSON.stringify({ active: root.active, screen: root.screen, selected: root.selected, undo: root.undoLabel, message: root.message });
        }

        function select(edge: string, id: string): string {
            return root.select(edge, id) ? "ok" : "edit.error.none";
        }

        function place(edge: string, id: string, bar: string, section: string, before: string): string {
            const e = root.place(edge, id, bar, section, before);
            return e === "" ? "ok" : e;
        }

        function remove(): string {
            const e = root.remove();
            return e === "" ? "ok" : e;
        }

        function undo(): string {
            const e = root.undo();
            return e === "" ? "ok" : e;
        }
    }
}
