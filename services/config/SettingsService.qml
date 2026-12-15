pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.config
import "settingsLogic.js" as Logic
import "barSettingsLogic.js" as BarLogic
import "../theme/appearanceLogic.js" as Appearance

// The settings window's shared state and its only way to change settings
// (COMPONENT_SPECS.md §34.2, §34.4). The window itself is the module
// modules/settings; the Launcher, the dashboard and the global shortcut open
// it through here.
//
//   - openSection(section, path): opens the window on a section (or the last
//     one with ""), and asks to raise it when it is already open. `path`
//     names a field to focus, or "".
//   - apply(path, value): checks the value (settingsLogic.validate) and saves
//     it with ConfigService at once. Returns "" or the translation key of why
//     it was refused; nothing is saved then.
//   - blocks(id): the fields of a section in titled blocks (settingsLogic).
//   - search(query, max): translated settings and sections matching a query,
//     [{ section, path, label, description, sectionTitle, icon }].
//   - barWidgets(edge), widgetTypes(edge): a bar's widgets as the editor
//     shows them and the types that fit it; editWidget(edge, op, id, arg)
//     changes them (barSettingsLogic.js) and saves at once, like apply.
//
// IPC: `qs ipc call settings open <section|"">`, `close`, `status`,
// `set <path> <json value>`, `search <query>`,
// `editWidget <edge> <op> <id|type> <json arg>`.
Singleton {
    id: root

    readonly property var sections: Logic.SECTIONS
    readonly property bool isOpen: d.open
    readonly property string section: d.section
    readonly property string focusPath: d.focusPath
    readonly property string status: ConfigService.status === "initializing" ? "initializing" : "ready"
    readonly property string errorString: ""

    // The window is open and should come to the front.
    signal raiseRequested()

    // The Settings section with a widget type's options ("bars" for none).
    // The fields of section `id` in blocks (settingsLogic.blocks).
    function blocks(id: string): var {
        return Logic.blocks(Logic.section(id));
    }

    function sectionForWidget(type: string): string {
        return Logic.sectionForWidget(type);
    }

    function openSection(section: string, path: string) {
        const id = Logic.section(section) !== null ? section : (Logic.section(d.section) !== null ? d.section : Logic.SECTIONS[0].id);
        if (section !== "" && id !== section)
            console.warn(log, `unknown settings section "${section.slice(0, 40)}"`);
        d.section = id;
        d.focusPath = Logic.sectionOf(path) === id ? path : "";
        if (d.open)
            root.raiseRequested();
        d.open = true;
    }

    function close() {
        d.open = false;
        d.focusPath = "";
    }

    function value(path: string): var {
        if (path.startsWith("appearance.")) {
            const key = path.slice("appearance.".length);
            return key === "profile" ? Appearance.profileOf(ConfigService.values.appearance) : Appearance.effective(ConfigService.values.appearance)[key];
        }
        return ConfigService.get(path);
    }

    function apply(path: string, value: var): string {
        const checked = Logic.validate(path, value, ConfigService.values);
        if (checked.error !== "")
            return checked.error;
        // The visual profile: a profile, or a detail that makes it Custom.
        if (path.startsWith("appearance.")) {
            const key = path.slice("appearance.".length);
            const current = ConfigService.values.appearance;
            if (JSON.stringify(root.value(path)) === JSON.stringify(checked.value))
                return "";
            const next = key === "profile" ? Appearance.choose(current, checked.value) : Appearance.customize(current, key, checked.value);
            if (next === null)
                return "settings.error.option";
            const error = ConfigService.setAll([{ path: "appearance.profile", value: next.profile }]
                .concat(Object.keys(next.custom).map(k => ({ path: `appearance.custom.${k}`, value: next.custom[k] }))));
            if (error !== "") {
                console.warn(log, `${path} not saved: ${error}`);
                return "settings.error.save";
            }
            return "";
        }
        if (JSON.stringify(ConfigService.get(path)) === JSON.stringify(checked.value))
            return "";
        const error = ConfigService.set(path, checked.value);
        if (error !== "") {
            console.warn(log, `${path} not saved: ${error}`);
            return "settings.error.save";
        }
        return "";
    }

    // Applications to offer for exceptions and rules (settingsLogic.knownApps).
    function knownApps(historyApps: var): var {
        return Logic.knownApps(historyApps, ConfigService.values.notifications?.dnd?.exceptions, ConfigService.values.notifications?.rules);
    }

    // { urgency, kind } of an application's rule, "" for its own.
    function ruleOf(app: string): var {
        return Logic.ruleOf(ConfigService.values.notifications?.rules, app);
    }

    function barWidgets(edge: string): var {
        return BarLogic.entries(ConfigService.values.bars, edge);
    }

    function widgetTypes(edge: string): var {
        return BarLogic.typesFor(edge);
    }

    // op: "add" (id is the type), "remove", "move" (arg -1 or 1), "shown"
    // (arg true or false), "option" (arg { key, value }), "bar" (arg: the
    // other edge), "place" (arg { bar, section, before }: edit mode's
    // drag-and-drop) or "insert" (arg { item, index }: undo of a remove; id
    // is unused). Returns "" or the translation key of why it was refused.
    function editWidget(edge: string, op: string, id: string, arg: var): string {
        const bars = ConfigService.values.bars;
        const path = `bars.${edge}.widgets`;
        if (op === "place") {
            const placed = BarLogic.place(bars, edge, id, String(arg?.bar ?? ""), String(arg?.section ?? ""), String(arg?.before ?? ""));
            if (placed.error !== "")
                return placed.error;
            // The bar it leaves first, so its id is free on the other one.
            const edges = [edge].concat(Object.keys(placed.lists).filter(e => e !== edge));
            const before = BarLogic.rawList(bars, edge);
            let error = "";
            for (const e of edges) {
                error = root.apply(`bars.${e}.widgets`, placed.lists[e]);
                if (error !== "")
                    break;
            }
            if (error !== "" && edges.length > 1)
                root.apply(path, before);
            return error;
        }
        if (op === "bar") {
            const moved = BarLogic.moveToBar(bars, edge, id, String(arg));
            if (moved.error !== "")
                return moved.error;
            const before = BarLogic.rawList(bars, edge);
            const error = root.apply(path, moved.from) || root.apply(`bars.${arg}.widgets`, moved.to);
            if (error !== "")
                root.apply(path, before);
            return error;
        }
        const step = op === "add" ? BarLogic.add(bars, edge, id)
            : op === "remove" ? BarLogic.remove(bars, edge, id)
            : op === "move" ? BarLogic.move(bars, edge, id, Number(arg))
            : op === "shown" ? BarLogic.show(bars, edge, id, arg)
            : op === "option" ? BarLogic.setOption(bars, edge, id, String(arg?.key ?? ""), arg?.value)
            : op === "insert" ? BarLogic.reinsert(bars, edge, arg?.item ?? null, Number(arg?.index))
            : { list: null, error: "settings.error.unknown" };
        return step.error !== "" ? step.error : root.apply(path, step.list);
    }

    function search(query: string, max: int): var {
        return Logic.search(d.entries, query, max);
    }

    QtObject {
        id: d

        property bool open: false
        property string section: ""
        property string focusPath: ""

        // Translated, so they follow the language.
        readonly property var entries: {
            const out = [];
            for (const s of Logic.SECTIONS) {
                const title = TranslationService.tr(`settings.section.${s.id}`);
                out.push({ section: s.id, path: "", label: title, description: TranslationService.tr(`settings.section.${s.id}.description`), sectionTitle: title, icon: s.icon });
                for (const f of s.fields)
                    out.push({ section: s.id, path: f.path, label: TranslationService.tr(`settings.field.${f.path}.label`),
                        description: TranslationService.tr(`settings.field.${f.path}.description`), sectionTitle: title, icon: s.icon,
                        keywords: (f.options ?? []).map(o => TranslationService.tr(`settings.option.${f.path}.${o}`)).join(" ") });
            }
            return out;
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.config"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "settings"

        function open(section: string): string {
            root.openSection(section, "");
            return "ok";
        }

        function close(): string {
            root.close();
            return "ok";
        }

        function status(): string {
            return JSON.stringify({ open: root.isOpen, section: root.section, focusPath: root.focusPath });
        }

        function set(path: string, json: string): string {
            let value;
            try {
                value = JSON.parse(json);
            } catch (e) {
                return "settings.error.json";
            }
            const error = root.apply(path, value);
            return error === "" ? "ok" : error;
        }

        function search(query: string): string {
            return JSON.stringify(root.search(query, 8).map(e => ({ section: e.section, path: e.path })));
        }

        function editWidget(edge: string, op: string, id: string, json: string): string {
            let arg;
            try {
                arg = JSON.parse(json);
            } catch (e) {
                return "settings.error.json";
            }
            const error = root.editWidget(edge, op, id, arg);
            return error === "" ? "ok" : error;
        }
    }
}
