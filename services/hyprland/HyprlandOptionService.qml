pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "hyprlandCatalogLogic.js" as Catalog
import "hyprlandOptionLogic.js" as Logic

// qmllint disable import

// Hyprland's settings from Settings (P5-031, hyprlandOptionLogic.js): the
// options, animations and curves of `hyprland` in the configuration, applied
// live with `hyprctl eval` at start, on every change and after a
// configuration reload, never by editing the user's files. Hyprland's own
// value of each option is read before mao-shell first sets it and kept in
// $XDG_RUNTIME_DIR/mao-shell/hyprland-<instance>.json; an option taken out of
// the configuration goes back to it. A reload brings Hyprland's own values
// back by itself, so they are read again.
//
//   status: "initializing", "ready" or "unavailable" (no usable hyprctl);
//   settings: what mao-shell sets ({ options, animations, curves });
//   own: { options: { <name>: { kind, value } }, animations, curves }:
//        Hyprland's own, for what mao-shell sets;
//   refused: names Hyprland or the checks refused; applyError: "" or what
//            failed ("lua": not a Lua configuration).
//
// For Settings (step 4): watch(name) asks for an option's own value, also of
// one mao-shell does not set; ownValue(name), value(name) (mao-shell's, else
// its own), isSet(name), set(name, value), reset(name); the same for the
// animations with animation(leaf), isAnimationSet, setAnimation(leaf, change)
// and resetAnimation; curves: every curve that can be chosen.
//
// For the advanced list (step 6): readCatalog() asks Hyprland for every
// option it has; catalog: hyprlandCatalogLogic's entries; catalogStatus:
// "idle", "reading", "ready" or "unavailable"; kind(name): a watched option's
// kind, "" while not read or when Hyprland cannot read it (wasRead tells
// them apart).
//
// IPC: `qs ipc call hyprlandOptions status` (JSON), `refresh`,
// `set <name> <json value>`, `reset <name>`, `readCatalog`, `find <words>`
// (JSON).
Singleton {
    id: root

    readonly property string status: d.status
    readonly property var settings: d.settings
    readonly property var own: d.state
    readonly property var refused: d.refused
    readonly property string applyError: d.applyError
    // MAO_SHELL_HYPRLAND_STATE replaces it in tests.
    readonly property string stateFile: Quickshell.env("MAO_SHELL_HYPRLAND_STATE") || `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/hyprland-${(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "none").replace(/[^A-Za-z0-9_]/g, "")}.json`

    readonly property var curves: Logic.valid([{ name: "default", points: [0, 0.75, 0.15, 1] }, { name: "linear", points: [0, 0, 1, 1] }]
        .concat(d.ownCurves, d.settings.curves), Logic.checkCurve, "name", 200).list

    function watch(name: string) {
        if (d.watched.includes(name) || Logic.blocked(name) !== "")
            return;
        d.watched = d.watched.concat([name]);
        Qt.callLater(d.look);
    }

    function ownValue(name: string): var {
        return (d.state.options[name] ?? d.seen.options[name])?.value;
    }

    readonly property var catalog: d.catalog
    readonly property string catalogStatus: d.catalogStatus

    function readCatalog() {
        if (cataloguer.running || d.catalogStatus === "ready")
            return;
        d.catalogStatus = cataloguer.run() ? "reading" : "unavailable";
    }

    function kind(name: string): string {
        return (d.state.options[name] ?? d.seen.options[name])?.kind ?? "";
    }

    function wasRead(name: string): bool {
        return d.read.includes(name);
    }

    function isSet(name: string): bool {
        return d.settings.options.some(o => o.name === name);
    }

    function value(name: string): var {
        return root.isSet(name) ? d.settings.options.find(o => o.name === name).value : root.ownValue(name);
    }

    // Both return "" or a translation key.
    function set(name: string, value: var): string {
        const option = Logic.checkOption({ name: name, value: value });
        return option === null ? "settings.error.type" : d.save("options", Logic.withEntry(d.settings.options, "name", name, option));
    }

    function reset(name: string): string {
        return d.save("options", Logic.withEntry(d.settings.options, "name", name, null));
    }

    function isAnimationSet(leaf: string): bool {
        return d.settings.animations.some(a => a.leaf === leaf);
    }

    function animation(leaf: string): var {
        return d.settings.animations.find(a => a.leaf === leaf) ?? Logic.ownAnimation(d.state.animations ?? d.seen.animations, leaf)
            ?? { leaf: leaf, enabled: true, speed: 8, bezier: "default", style: "" };
    }

    function setAnimation(leaf: string, change: var): string {
        const animation = Logic.checkAnimation(Object.assign({}, root.animation(leaf), change, { leaf: leaf }));
        return animation === null ? "settings.error.type" : d.save("animations", Logic.withEntry(d.settings.animations, "leaf", leaf, animation));
    }

    function resetAnimation(leaf: string): string {
        return d.save("animations", Logic.withEntry(d.settings.animations, "leaf", leaf, null));
    }

    // Applies the settings again.
    function refresh() {
        d.sync();
    }

    QtObject {
        id: d

        readonly property var settings: Logic.settingsFrom(ConfigService.values.hyprland)
        property string status: "initializing"
        property var state: Logic.parseState("")
        property var refused: []
        property string applyError: ""
        // "" or what the runner is doing: "kept", "read", "store", "apply".
        property string step: ""
        property bool again: false
        property bool started: false
        property var next: null
        // Options Settings shows, and the own values read for them. Once
        // mao-shell sets one, `state` has its own value.
        property var watched: []
        // The watched options Hyprland was asked for already.
        property var read: []
        property var catalog: []
        property string catalogStatus: "idle"
        property var seen: ({ options: {}, animations: null, curves: [] })
        readonly property var ownCurves: d.state.animations !== null ? d.state.curves : d.seen.curves

        function save(key: string, list: var): string {
            const error = ConfigService.set(`hyprland.${key}`, list);
            if (error !== "")
                console.warn(log, `${key} not saved: ${error}`);
            return error === "" ? "" : "settings.error.save";
        }

        function look() {
            if (d.watched.length === 0 || looker.running)
                return;
            looker.asked = d.watched;
            looker.command = Logic.readCommand(d.watched);
            looker.run();
        }

        // Every change of the configuration makes a new object: only different
        // settings are applied again.
        readonly property string key: JSON.stringify(d.settings)

        onKeyChanged: {
            if (d.settings.dropped > 0)
                console.warn(log, `${d.settings.dropped} Hyprland setting(s) not valid, left out`);
            if (d.started)
                d.sync();
        }

        function run(step: string, command: var) {
            d.step = step;
            runner.command = command;
            if (!runner.run()) {
                d.status = "unavailable";
                d.finish("could not run hyprctl");
            }
        }

        function sync() {
            if (d.step !== "") {
                d.again = true;
                return;
            }
            const unread = Logic.unread(d.settings, d.state);
            const animations = d.state.animations === null && (d.settings.animations.length > 0 || d.settings.curves.length > 0);
            if (unread.length > 0 || animations)
                d.run("read", Logic.readCommand(unread));
            else
                d.apply();
        }

        // The own values are written before anything is changed, so a
        // stopped shell never takes mao-shell's values for Hyprland's.
        function apply() {
            d.next = Logic.plan(d.settings, d.state);
            if (d.next.command === null) {
                d.status = "ready";
                d.finish("");
                return;
            }
            d.state = d.next.state;
            d.run("store", Logic.storeCommand(root.stateFile, d.state));
        }

        function finish(error: string) {
            if (error !== "" && error !== d.applyError)
                console.warn(log, `Hyprland settings: ${error}`);
            d.applyError = error;
            d.step = "";
            if (d.again) {
                d.again = false;
                d.sync();
            }
        }
    }

    CommandRunner {
        id: runner

        label: "hyprland settings"
        timeoutMs: 10000

        onFinished: result => {
            const ok = result.outcome === "ok";
            switch (d.step) {
            case "kept":
                d.state = Logic.parseState(result.stdout);
                d.started = true;
                d.step = "";
                d.sync();
                return;
            case "read": {
                const read = ok ? Logic.parseRead(result.stdout) : null;
                if (read === null) {
                    d.status = "unavailable";
                    d.finish("Hyprland did not answer");
                    return;
                }
                // A reload meanwhile: these may be mao-shell's values.
                if (d.again) {
                    d.finish("");
                    return;
                }
                d.state = Object.assign({}, d.state, { options: Object.assign({}, d.state.options, read.options) },
                    d.state.animations === null ? { animations: read.animations, curves: read.curves } : {});
                d.step = "";
                d.apply();
                return;
            }
            case "store":
                if (!ok) {
                    d.finish("could not keep Hyprland's own values, nothing changed");
                    return;
                }
                d.run("apply", d.next.command);
                return;
            case "apply": {
                if (!ok) {
                    d.status = "unavailable";
                    d.finish(`hyprctl ${result.outcome}`);
                    return;
                }
                const answer = Logic.evalResult(result.stdout);
                d.status = "ready";
                d.refused = d.next.wrong.concat(answer.refused);
                if (d.refused.length > 0)
                    console.warn(log, `refused: ${d.refused.join(", ")}`);
                else if (answer.ok)
                    console.info(log, `${d.settings.options.length} option(s) and ${d.settings.animations.length} animation(s) applied`);
                d.finish(answer.ok || answer.refused.length > 0 ? "" : "lua");
                return;
            }
            }
        }
    }

    // Reads the own values Settings shows.
    CommandRunner {
        id: looker

        property var asked: []

        label: "hyprland options"
        timeoutMs: 10000

        onFinished: result => {
            const read = result.outcome === "ok" ? Logic.parseRead(result.stdout) : null;
            if (read !== null) {
                d.seen = read;
                d.read = looker.asked;
            }
            if (looker.asked.length !== d.watched.length)
                Qt.callLater(d.look);
        }
    }

    CommandRunner {
        id: cataloguer

        label: "hyprland option catalogue"
        command: ["hyprctl", "-j", "descriptions"]
        timeoutMs: 5000

        onFinished: result => {
            const list = result.outcome === "ok" ? Catalog.parseCatalog(result.stdout) : null;
            d.catalog = list ?? [];
            d.catalogStatus = list === null ? "unavailable" : "ready";
        }
    }

    Connections {
        target: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== "" ? Hyprland : null

        function onRawEvent(event) {
            if (event.name === "configreloaded" && d.started) {
                d.state = Logic.parseState("");
                d.sync();
                d.look();
            }
        }
    }

    Component.onCompleted: d.run("kept", ["sh", "-c", 'cat -- "$1" 2>/dev/null; true', "sh", root.stateFile])

    LoggingCategory {
        id: log

        name: "mao.services.hyprlandoptions"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "hyprlandOptions"

        function status(): string {
            return JSON.stringify({ status: root.status, options: root.settings.options.length, animations: root.settings.animations.length,
                own: root.own.options, refused: root.refused, applyError: root.applyError });
        }

        // Starts reading the catalogue.
        function readCatalog(): string {
            root.readCatalog();
            return "ok";
        }

        // The options with these words, as Settings finds them (JSON).
        function find(words: string): string {
            return JSON.stringify(Catalog.find(root.catalog, "", words));
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }

        function set(name: string, json: string): string {
            let value;
            try {
                value = JSON.parse(json);
            } catch (e) {
                return "settings.error.json";
            }
            return root.set(name, value) || "ok";
        }

        function reset(name: string): string {
            return root.reset(name) || "ok";
        }
    }
}
