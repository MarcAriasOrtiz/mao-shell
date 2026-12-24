pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.applications
import qs.services.config
import qs.services.layout
import qs.services.notifications
import qs.services.wallpaper
import "../../components/icons/iconLogic.js" as Icons
import "activityLogic.js" as Logic

// Activity profiles (COMPONENT_SPECS.md §28.3-28.4, P5-018): Gaming, Work,
// Study... each a combination of a visual profile, a bar layout profile, a
// palette, Do Not Disturb and one of the user's launcher actions, every part
// optional (activityLogic.js). Kept by ConfigService as `activity.profiles`,
// `activity.rules`, `activity.active` and `activity.before`.
//
//   - profiles: the valid profiles; active: the name switched on, or "".
//   - switchTo(name): switches a profile on, or "" for none. Each part goes
//     through its service (SettingsService, LayoutService, PaletteService,
//     DoNotDisturbService, ActionService). Before the first profile the
//     state of the parts is kept in `activity.before`, and "None" puts it
//     back. Returns "" or a translation key.
//   - Rules: while an application of an enabled rule is open, its profile is
//     switched on (the first rule in the list wins), and with `restore` the
//     one from before comes back when it closes. A manual switch quiets the
//     rule in charge until it ends. An automatic switch never asks: a bar
//     layout that is not saved is not replaced (logged).
//
// IPC: `qs ipc call activity list`, `status`, `switch <name>` ("" for none).
// Tests (MAO_SHELL_TEST_ACTIVITY=1): `testApps <json list of app ids>` stands
// in for the open windows.
Singleton {
    id: root

    readonly property var profiles: d.parsed.profiles
    readonly property string active: root.profiles.find(p => Logic.sameName(p.name, ConfigService.values.activity?.active ?? ""))?.name ?? ""
    readonly property var rules: Logic.activeRules(ConfigService.values.activity?.rules, root.profiles)
    readonly property string status: "ready"
    readonly property var openApps: d.testApps ?? WindowService.windows.map(w => w.appId)

    function switchTo(name: string): string {
        d.auto = Logic.manual(d.auto);
        return d.apply(name, false);
    }

    // Renames a profile, and its name in the rules and as the active one.
    function rename(from: string, to: string): string {
        const r = Logic.rename(ConfigService.values.activity?.profiles ?? [], ConfigService.values.activity?.rules ?? [], ConfigService.values.activity?.active ?? "", from, to);
        if (r.error !== "")
            return r.error;
        const e = ConfigService.setAll([
            { path: "activity.profiles", value: r.profiles },
            { path: "activity.rules", value: r.rules },
            { path: "activity.active", value: r.active }
        ]);
        return e === "" ? "" : "activity.error.save";
    }

    function find(name: string): var {
        return root.profiles.find(p => Logic.sameName(p.name, name)) ?? null;
    }

    onOpenAppsChanged: d.follow()
    onRulesChanged: d.follow()

    QtObject {
        id: d

        readonly property var parsed: Logic.profilesOf(ConfigService.values.activity?.profiles, Icons.NAMES)
        property var auto: Logic.initialState()
        property var testApps: null

        onParsedChanged: {
            for (const error of d.parsed.errors)
                console.warn(log, `activity.profiles: ${error}, ignored`);
        }

        // The automatic switching, after the open applications or the rules
        // changed.
        function follow() {
            const r = Logic.step(d.auto, root.rules, root.openApps, root.active);
            d.auto = r.state;
            if (r.switchTo !== null) {
                console.info(log, `rule: switching to ${r.switchTo === "" ? "none" : `"${r.switchTo}"`}`);
                d.apply(r.switchTo, true);
            }
        }

        // The parts as they are now.
        function now(): var {
            return {
                visual: SettingsService.value("appearance.profile") ?? "",
                layout: LayoutService.active,
                palette: WallpaperService.style === "" ? "normal" : WallpaperService.style,
                dnd: DoNotDisturbService.active ? "on" : "off"
            };
        }

        function apply(name: string, automatic: bool): string {
            const before = ConfigService.values.activity?.before ?? {};
            if (name === "") {
                if (root.active === "")
                    return "";
                const parts = Logic.restoreParts(before.saved ? before : null, d.now());
                d.applyParts(parts, automatic);
                d.save([{ path: "activity.active", value: "" }, { path: "activity.before.saved", value: false }]);
                console.info(log, "none: parts from before put back");
                return "";
            }
            const profile = root.find(name);
            if (profile === null) {
                console.warn(log, `no profile "${name}"`);
                return "activity.error.missing";
            }
            const changes = [{ path: "activity.active", value: profile.name }];
            if (root.active === "" || !before.saved) {
                const n = d.now();
                changes.push({ path: "activity.before.saved", value: true });
                for (const k of ["visual", "layout", "palette", "dnd"])
                    changes.push({ path: `activity.before.${k}`, value: n[k] });
            }
            const current = d.now();
            const parts = {};
            for (const k of ["visual", "layout", "palette", "dnd"]) {
                if (profile[k] !== "" && profile[k] !== current[k])
                    parts[k] = profile[k];
            }
            d.applyParts(parts, automatic);
            d.save(changes);
            if (profile.action !== "") {
                const error = ActionService.run(profile.action);
                if (error !== "")
                    console.warn(log, `"${profile.name}": action "${profile.action}" not run: ${error}`);
            }
            console.info(log, `switched to "${profile.name}"${automatic ? " by a rule" : ""}`);
            return "";
        }

        function applyParts(parts: var, automatic: bool) {
            if (parts.visual !== undefined) {
                const e = SettingsService.apply("appearance.profile", parts.visual);
                if (e !== "")
                    console.warn(log, `visual profile not changed: ${e}`);
            }
            if (parts.layout !== undefined) {
                if (automatic && LayoutService.unsaved)
                    console.warn(log, "bar layout not replaced: the current one is not saved");
                else if (LayoutService.requestApply(parts.layout) !== "")
                    console.warn(log, `bar layout "${parts.layout}" not applied: ${LayoutService.error}`);
            }
            if (parts.palette !== undefined) {
                const e = PaletteService.choose(parts.palette);
                if (e !== "")
                    console.warn(log, `palette not changed: ${e}`);
            }
            if (parts.dnd === "on")
                DoNotDisturbService.turnOn();
            else if (parts.dnd === "off")
                DoNotDisturbService.turnOff();
        }

        function save(changes: var) {
            const e = ConfigService.setAll(changes);
            if (e !== "")
                console.warn(log, `activity not saved: ${e}`);
        }
    }

    // A custom action's step "activity:<name>" (P5-019).
    Connections {
        target: ActionService

        function onActivityRequested(name: string) {
            root.switchTo(name);
        }
    }

    IpcHandler {
        target: "activity"

        function list(): string {
            return JSON.stringify(root.profiles);
        }

        function status(): string {
            return JSON.stringify({ active: root.active, rules: root.rules.length, openApps: root.openApps });
        }

        function switchTo(name: string): string {
            const e = root.switchTo(name);
            return e === "" ? "ok" : e;
        }

        function testApps(json: string): string {
            if ((Quickshell.env("MAO_SHELL_TEST_ACTIVITY") || "") !== "1")
                return "refused";
            try {
                const list = JSON.parse(json);
                d.testApps = Array.isArray(list) ? list.map(String) : null;
            } catch (e) {
                return "invalid";
            }
            return "ok";
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.activity"
        defaultLogLevel: LoggingCategory.Info
    }
}
