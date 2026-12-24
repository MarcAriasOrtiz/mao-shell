pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "configLogic.js" as Logic
import "../../core/widgetRegistry.js" as Registry
import "../theme/appearanceLogic.js" as Appearance

// Single owner of persistent configuration (DESIGN_PATTERNS.md §5).
//
// Defaults: config/defaults.json in the shell directory (also the schema).
// User overrides: $XDG_CONFIG_HOME/mao-shell/config.json, created only when a
// setting is changed. Modules read `values` and change settings with set().
Singleton {
    id: root

    // Version of the configuration format this code understands. Must match
    // "version" in config/defaults.json.
    readonly property int currentVersion: 4

    // Merged configuration: defaults with valid user overrides applied.
    // Empty object until the defaults are loaded.
    readonly property var values: d.values

    // "initializing", "ready", "degraded" (user file ignored in part or in
    // whole; defaults in use) or "failed" (defaults unusable).
    readonly property string status: d.status
    readonly property string errorString: d.errors.join("; ")

    readonly property string userConfigPath: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/mao-shell/config.json`

    // Changes one setting, for example set("accessibility.reducedMotion", true).
    // Returns "" on success or the reason the change was rejected. The file is
    // written shortly afterwards.
    function set(path, value) {
        if (d.status === "initializing" || d.status === "failed")
            return d.reject(`config is ${d.status}`);
        if (d.userState === "invalid" || d.userState === "newer")
            return d.reject(`user config at ${root.userConfigPath} is not writable by this version (${d.userState}); fix or remove it first`);
        const r = Logic.setPath(d.user, d.defaults, root.currentVersion, path, value);
        if (!r.ok)
            return d.reject(r.error);
        d.user = r.user;
        d.rebuild();
        saveTimer.restart();
        console.info(log, `set ${path}`);
        return "";
    }

    // Changes several settings at once, [{ path, value }]: all of them or
    // none, with one rebuild (for example the four bars of a layout).
    // Returns "" on success or the reason the first refused one was rejected.
    function setAll(changes) {
        if (d.status === "initializing" || d.status === "failed")
            return d.reject(`config is ${d.status}`);
        if (d.userState === "invalid" || d.userState === "newer")
            return d.reject(`user config at ${root.userConfigPath} is not writable by this version (${d.userState}); fix or remove it first`);
        let user = d.user;
        for (const change of changes ?? []) {
            const r = Logic.setPath(user, d.defaults, root.currentVersion, change?.path, change?.value);
            if (!r.ok)
                return d.reject(r.error);
            user = r.user;
        }
        d.user = user;
        d.rebuild();
        saveTimer.restart();
        console.info(log, `set ${(changes ?? []).map(c => c.path).join(", ")}`);
        return "";
    }

    // Reads one merged setting by dotted path; undefined if it does not exist.
    function get(path) {
        return Logic.getPath(d.values, path);
    }

    // Reads one default setting by dotted path (a copy); undefined if it does
    // not exist.
    function defaultValue(path) {
        const value = Logic.getPath(d.defaults ?? {}, path);
        return value === undefined ? undefined : JSON.parse(JSON.stringify(value));
    }

    // Migrations from one format version to the next: { 1: user => user }.
    // 1 -> 2: bar widget options become shared groups (widgetRegistry.js).
    // 2 -> 3: the dashboard's tiles and header move into its General page.
    readonly property var migrations: ({ 1: Registry.liftOptions, 2: Logic.dashboardPages, 3: Appearance.fromDashboardBackground })

    QtObject {
        id: d

        property var defaults: null
        // User overrides as last read or set (always an object, possibly empty).
        property var user: ({})
        // "pending", "missing", "loaded", "invalid" or "newer".
        property string userState: "pending"
        // Original text and version of a user file that needed migration; a
        // backup of it is written before the migrated file replaces it.
        property string migratedFromText: ""
        property int migratedFrom: 0

        property var values: ({})
        property string status: "initializing"
        property var errors: []
        property var userErrors: []

        function reject(reason) {
            console.warn(log, `set rejected: ${reason}`);
            return reason;
        }

        function loadDefaults() {
            const r = Logic.parse(defaultsFile.text());
            if (!r.ok) {
                d.defaults = null;
                d.status = "failed";
                d.errors = [`defaults: ${r.error}`];
                console.error(log, `defaults unusable: ${r.error}`);
                return;
            }
            if (r.value.version !== root.currentVersion)
                console.warn(log, `defaults version ${r.value.version} differs from supported version ${root.currentVersion}`);
            d.defaults = r.value;
            d.rebuild();
        }

        function loadUser(text) {
            const parsed = Logic.parse(text);
            if (!parsed.ok) {
                d.userState = "invalid";
                d.user = ({});
                d.userErrors = [`user config: ${parsed.error}`];
                d.rebuild();
                return;
            }
            const migrated = Logic.migrate(parsed.value, root.currentVersion, root.migrations);
            if (!migrated.ok) {
                d.userState = "newer";
                d.user = parsed.value;
                d.userErrors = [`user config: ${migrated.error}`];
                d.rebuild();
                return;
            }
            if (migrated.applied.length > 0) {
                d.migratedFromText = text;
                d.migratedFrom = migrated.from;
                console.info(log, `user config migrated in memory: ${migrated.applied.join(", ")}`);
            }
            d.userState = "loaded";
            d.user = migrated.user;
            d.userErrors = [];
            d.rebuild();
        }

        function rebuild() {
            if (d.defaults === null || d.userState === "pending")
                return;
            const merged = Logic.merge(d.defaults, d.user);
            const errors = d.userErrors.concat(merged.errors);
            for (const e of merged.errors)
                console.warn(log, `ignored user setting: ${e}`);
            for (const key of merged.unknown)
                console.warn(log, `unknown user setting ignored (kept in file): ${key}`);
            d.values = merged.values;
            d.errors = errors;
            const next = errors.length > 0 ? "degraded" : "ready";
            if (next !== d.status) {
                d.status = next;
                if (next === "ready")
                    console.info(log, `ready (user config: ${d.userState})`);
                else
                    console.warn(log, `degraded: ${errors.join("; ")}`);
            }
        }

        function writeUser() {
            userFile.setText(Logic.serialize(d.user));
        }

        function save() {
            if (d.migratedFromText !== "") {
                // Keep the pre-migration file next to the new one.
                backupFile.setText(d.migratedFromText);
                return;
            }
            d.writeUser();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.config"
        defaultLogLevel: LoggingCategory.Info
    }

    FileView {
        id: defaultsFile

        path: Quickshell.shellPath("config/defaults.json")
        watchChanges: true
        printErrors: false
        onLoaded: d.loadDefaults()
        onFileChanged: reload()
        onLoadFailed: err => {
            d.defaults = null;
            d.status = "failed";
            d.errors = [`defaults: ${FileViewError.toString(err)}`];
            console.error(log, `cannot read defaults at ${path}: ${FileViewError.toString(err)}`);
        }
    }

    FileView {
        id: userFile

        path: root.userConfigPath
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onLoaded: d.loadUser(text())
        onFileChanged: reload()
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound) {
                d.userState = "missing";
                d.user = ({});
                d.userErrors = [];
            } else {
                d.userState = "invalid";
                d.user = ({});
                d.userErrors = [`user config: ${FileViewError.toString(err)}`];
            }
            d.rebuild();
        }
        onSaved: {
            console.debug(log, `saved ${path}`);
            // A watch cannot be set while the parent directory does not exist;
            // after the first write creates it, re-arm the watch.
            watchChanges = false;
            watchChanges = true;
        }
        onSaveFailed: err => console.error(log, `cannot write ${path}: ${FileViewError.toString(err)}`)
    }

    FileView {
        id: backupFile

        path: d.migratedFrom > 0 ? `${root.userConfigPath}.v${d.migratedFrom}.bak` : ""
        atomicWrites: true
        printErrors: false
        blockLoading: true
        onSaved: {
            console.info(log, `backup written to ${path}`);
            d.migratedFromText = "";
            d.writeUser();
        }
        onSaveFailed: err => console.error(log, `backup failed, user config not written: ${FileViewError.toString(err)}`)
    }

    // Debounce: several set() calls in a row produce one write.
    Timer {
        id: saveTimer

        interval: 300
        onTriggered: d.save()
    }

    // Command-line access for scripts and diagnostics:
    //   qs ipc call config get accessibility.reducedMotion
    //   qs ipc call config set accessibility.reducedMotion true
    IpcHandler {
        target: "config"

        function get(path: string): string {
            const value = root.get(path);
            return value === undefined ? "" : JSON.stringify(value);
        }

        function set(path: string, json: string): string {
            const parsed = Logic.parse(`{"v": ${json}}`);
            if (!parsed.ok)
                return `error: value must be JSON (${parsed.error})`;
            const error = root.set(path, parsed.value.v);
            return error === "" ? "ok" : `error: ${error}`;
        }

        function status(): string {
            return root.errorString === "" ? root.status : `${root.status}: ${root.errorString}`;
        }
    }
}
