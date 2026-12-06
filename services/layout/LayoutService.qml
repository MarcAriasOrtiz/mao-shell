pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.config
import qs.services.panels
import "layoutLogic.js" as Logic

// Layout profiles (COMPONENT_SPECS.md §6.4, P4-021): saved copies of the four
// bars, kept by ConfigService as `layouts.profiles` and `layouts.active`
// (layoutLogic.js).
//
//   - profiles: [{ name, valid, active, current }]; active: the name applied
//     last ("" for none); unsaved: the bars show a layout kept in no profile
//     and different from the default.
//   - save(name), update(name), rename(name, newName), duplicate(name):
//     change the list at once.
//   - requestApply(name), requestDefault(): replace the bars with a profile or
//     the default layout. When the current layout is unsaved they ask first
//     (PanelService.confirm), since it would be lost. An invalid profile is
//     never applied.
//   - requestDelete(name): always asks first.
// Each returns "" or a translation key, also kept in `error` until the next
// step.
//
// IPC: `qs ipc call layouts list`, `save <name>`, `update <name>`,
// `rename <name> <new>`, `duplicate <name>`, `apply <name>`, `restoreDefault`,
// `remove <name>`. Without a screen for the confirmation, steps that ask are
// refused.
Singleton {
    id: root

    readonly property var profiles: Logic.entries(ConfigService.values.layouts?.profiles, ConfigService.values.layouts?.active, ConfigService.values.bars)
    readonly property string active: ConfigService.values.layouts?.active ?? ""
    readonly property bool unsaved: !root.profiles.some(p => p.current) && !Logic.same(ConfigService.values.bars, ConfigService.defaultValue("bars"))
    readonly property string error: d.error

    function save(name: string): string {
        const r = Logic.save(d.saved(), name, ConfigService.values.bars);
        return r.error !== "" ? d.fail(r.error) : d.write(r.profiles, Logic.cleanName(name));
    }

    function update(name: string): string {
        const r = Logic.update(d.saved(), name, ConfigService.values.bars);
        return r.error !== "" ? d.fail(r.error) : d.write(r.profiles, Logic.cleanName(name));
    }

    function rename(name: string, newName: string): string {
        const r = Logic.rename(d.saved(), name, newName);
        if (r.error !== "")
            return d.fail(r.error);
        const renamedActive = Logic.sameName(name, root.active);
        return d.write(r.profiles, renamedActive ? Logic.cleanName(newName) : null);
    }

    function duplicate(name: string): string {
        const r = Logic.duplicate(d.saved(), name);
        return r.error !== "" ? d.fail(r.error) : d.write(r.profiles, null);
    }

    function requestApply(name: string): string {
        const a = Logic.applied(d.saved(), name);
        if (a.error !== "")
            return d.fail(a.error);
        if (!root.unsaved)
            return d.apply(a.bars, a.name);
        return d.ask({ kind: "apply", name: a.name });
    }

    function requestDefault(): string {
        if (!root.unsaved)
            return d.apply(ConfigService.defaultValue("bars"), "");
        return d.ask({ kind: "default", name: "" });
    }

    function requestDelete(name: string): string {
        const i = d.saved().findIndex(p => Logic.sameName(p.name, name));
        if (i < 0)
            return d.fail("layout.error.notFound");
        return d.ask({ kind: "delete", name: d.saved()[i].name });
    }

    QtObject {
        id: d

        property string error: ""
        // The confirmation asked for: { id, kind, name }.
        property var pending: null

        function saved(): var {
            return Logic.profilesOf(ConfigService.values.layouts?.profiles);
        }

        function fail(key: string): string {
            d.error = key;
            return key;
        }

        // Saves the list, and the active name unless `active` is null.
        function write(profiles: var, active: var): string {
            if (ConfigService.set("layouts.profiles", profiles) !== "")
                return d.fail("layout.error.save");
            if (active !== null && ConfigService.set("layouts.active", active) !== "")
                return d.fail("layout.error.save");
            d.error = "";
            return "";
        }

        // Replaces the four bars and the active name in one change.
        function apply(bars: var, name: string): string {
            if (Logic.barsError(bars) !== "")
                return d.fail("layout.error.invalid");
            const changes = [{ path: "layouts.active", value: name }];
            for (const edge of Logic.EDGES) {
                changes.push({ path: `bars.${edge}.visibility`, value: bars[edge].visibility });
                changes.push({ path: `bars.${edge}.widgets`, value: bars[edge].widgets });
            }
            if (ConfigService.setAll(changes) !== "")
                return d.fail("layout.error.save");
            console.info(log, name === "" ? "default layout applied" : "layout profile applied");
            d.error = "";
            return "";
        }

        function ask(request: var): string {
            const kind = request.kind;
            const id = PanelService.confirm({
                title: TranslationService.tr(`layout.${kind}.title`, { name: request.name }),
                message: TranslationService.tr(`layout.${kind}.message`, { name: request.name }),
                confirmText: TranslationService.tr(`layout.${kind}.confirm`),
                icon: kind === "delete" ? "trash" : "dashboard",
                destructive: true
            });
            if (id === 0)
                return d.fail("layout.error.confirm");
            d.pending = Object.assign({ id: id }, request);
            d.error = "";
            return "";
        }
    }

    Connections {
        target: PanelService

        function onAnswered(id: int, accepted: bool) {
            if (d.pending === null || d.pending.id !== id)
                return;
            const pending = d.pending;
            d.pending = null;
            if (!accepted)
                return;
            if (pending.kind === "delete") {
                const r = Logic.remove(d.saved(), pending.name);
                if (r.error !== "")
                    d.fail(r.error);
                else
                    d.write(r.profiles, Logic.sameName(pending.name, root.active) ? "" : null);
            } else if (pending.kind === "default") {
                d.apply(ConfigService.defaultValue("bars"), "");
            } else {
                // Checked again: the list may have changed meanwhile.
                const a = Logic.applied(d.saved(), pending.name);
                if (a.error !== "")
                    d.fail(a.error);
                else
                    d.apply(a.bars, a.name);
            }
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.layout"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "layouts"

        function list(): string {
            return JSON.stringify({ active: root.active, unsaved: root.unsaved, profiles: root.profiles, error: root.error });
        }

        function save(name: string): string {
            const e = root.save(name);
            return e === "" ? "ok" : e;
        }

        function update(name: string): string {
            const e = root.update(name);
            return e === "" ? "ok" : e;
        }

        function rename(name: string, newName: string): string {
            const e = root.rename(name, newName);
            return e === "" ? "ok" : e;
        }

        function duplicate(name: string): string {
            const e = root.duplicate(name);
            return e === "" ? "ok" : e;
        }

        function apply(name: string): string {
            const e = root.requestApply(name);
            return e === "" ? "ok" : e;
        }

        function restoreDefault(): string {
            const e = root.requestDefault();
            return e === "" ? "ok" : e;
        }

        function remove(name: string): string {
            const e = root.requestDelete(name);
            return e === "" ? "ok" : e;
        }
    }
}
