pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.config
import "settingsLogic.js" as Logic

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
//   - search(query, max): translated settings and sections matching a query,
//     [{ section, path, label, description, sectionTitle, icon }].
//
// IPC: `qs ipc call settings open <section|"">`, `close`, `status`,
// `set <path> <json value>`, `search <query>`.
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
        return ConfigService.get(path);
    }

    function apply(path: string, value: var): string {
        const checked = Logic.validate(path, value, ConfigService.values);
        if (checked.error !== "")
            return checked.error;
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
    }
}
