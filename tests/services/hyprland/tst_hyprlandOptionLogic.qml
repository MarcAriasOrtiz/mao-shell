import QtQuick
import QtTest
import "../../../services/hyprland/hyprlandOptionLogic.js" as Logic

// Hyprland's settings from Settings (P5-031).
TestCase {
    name: "HyprlandOptionLogic"

    readonly property string read: [
        '{"option": "decoration:blur:size", "int": 8, "set": true }',
        '{"option": "input:touchpad:tap-to-click", "bool": true, "set": true }',
        '{"option": "group:col.border_active", "gradient": "ff112233 ff445566 45deg", "set": true }',
        'invalid type (internal error)',
        '[[{"name":"global","overridden":true,"bezier":"default","enabled":true,"speed":8.00,"style":""},{"name":"windows","overridden":true,"bezier":"wind","enabled":true,"speed":6,"style":"slide"},{"name":"windowsIn","overridden":false,"bezier":"","enabled":true,"speed":0,"style":""},{"name":"fade","overridden":false,"bezier":"","enabled":true,"speed":0,"style":""}],[{"name":"wind","X0":0.05,"Y0":0.9,"X1":0.1,"Y1":1.05}]]'
    ].join("\n")

    function ownState() {
        const r = Logic.parseRead(read);
        return Object.assign(Logic.parseState(""), r);
    }

    function test_blocked() {
        compare(Logic.blocked("decoration:blur:size"), "");
        compare(Logic.blocked("group:col.border_active"), "");
        compare(Logic.blocked("general:gaps_in"), "windows");
        compare(Logic.blocked("input:kb_layout"), "keyboard");
        compare(Logic.blocked("debug:disable_logs"), "unsafe");
        compare(Logic.blocked("ecosystem:enforce_permissions"), "unsafe");
        compare(Logic.blocked("x"), "name");
        compare(Logic.blocked('a:b" })'), "name");
        compare(Logic.blocked(undefined), "name");
    }

    function test_luaValue() {
        compare(Logic.luaValue("bool", true), "true");
        compare(Logic.luaValue("bool", 1), null);
        compare(Logic.luaValue("int", 3), "3");
        compare(Logic.luaValue("int", 3.5), null);
        compare(Logic.luaValue("int", "cc3399ff"), '"0xcc3399ff"');
        compare(Logic.luaValue("float", 0.1), "0.1");
        compare(Logic.luaValue("str", 'a"b\\'), '"a\\"b\\\\"');
        compare(Logic.luaValue("str", "[[EMPTY]]"), '""');
        compare(Logic.luaValue("str", "a\nb"), null);
        compare(Logic.luaValue("css", "1 2 3 4"), "{ top = 1, right = 2, bottom = 3, left = 4 }");
        compare(Logic.luaValue("css", 5), "5");
        compare(Logic.luaValue("vec2", [1, 0.5]), "{ 1, 0.5 }");
        compare(Logic.luaValue("gradient", "ff112233 ff445566 45deg"), '{ colors = { "0xff112233", "0xff445566" }, angle = 45 }');
        compare(Logic.luaValue("gradient", "red"), null);
        compare(Logic.luaValue("other", 1), null);
    }

    function test_settingsFrom() {
        const s = Logic.settingsFrom({
            options: [{ name: "decoration:blur:size", value: 2 }, { name: "decoration:blur:size", value: 4 }, { name: "general:gaps_in", value: 4 }],
            animations: [{ leaf: "windows", enabled: true, speed: 6, bezier: "wind", style: "popin 80%" }, { leaf: 'x"', enabled: true, speed: 1, bezier: "wind", style: "" }],
            curves: [{ name: "wind", points: [0.05, 0.9, 0.1, 1.05] }, { name: "bad", points: [2, 0, 0, 0] }]
        });
        compare(s.options, [{ name: "decoration:blur:size", value: 4 }]);
        compare(s.animations.length, 1);
        compare(s.curves.length, 1);
        compare(s.dropped, 3);
        compare(Logic.settingsFrom(undefined).options, []);
    }

    function test_parseRead() {
        const r = Logic.parseRead(read);
        compare(Object.keys(r.options).length, 3);
        compare(r.options["decoration:blur:size"], { kind: "int", value: 8 });
        compare(r.animations.length, 4);
        compare(r.curves, [{ name: "wind", points: [0.05, 0.9, 0.1, 1.05] }]);
        compare(Logic.parseRead("Couldn't connect"), null);
    }

    function test_ownAnimation() {
        const a = Logic.parseRead(read).animations;
        compare(Logic.ownAnimation(a, "windows"), { leaf: "windows", enabled: true, speed: 6, bezier: "wind", style: "slide" });
        // Inherited: from windows, and from global.
        compare(Logic.ownAnimation(a, "windowsIn"), { leaf: "windowsIn", enabled: true, speed: 6, bezier: "wind", style: "" });
        compare(Logic.ownAnimation(a, "fadeLayersIn").speed, 8);
        compare(Logic.parentOf("specialWorkspaceIn"), "specialWorkspace");
        compare(Logic.parentOf("specialWorkspace"), "workspaces");
        compare(Logic.parentOf("fadeLayers"), "fade");
        compare(Logic.ownAnimation([], "windows"), null);
    }

    function test_plan() {
        const settings = Logic.settingsFrom({
            options: [{ name: "decoration:blur:size", value: 2 }, { name: "input:touchpad:tap-to-click", value: "yes" }],
            animations: [{ leaf: "fade", enabled: false, speed: 1, bezier: "wind", style: "" }, { leaf: "bogus", enabled: true, speed: 1, bezier: "wind", style: "" }]
        });
        compare(Logic.unread(settings, Logic.parseState("")), ["decoration:blur:size", "input:touchpad:tap-to-click"]);
        const p = Logic.plan(settings, ownState());
        const lua = p.command[4];
        verify(lua.includes("hl.config({ decoration = { blur = { size = 2 } } })"));
        // A wrong value: Hyprland's own stays.
        verify(lua.includes("hl.config({ input = { touchpad = { tap_to_click = true } } })"));
        verify(lua.includes('hl.config({ group = { col = { border_active = { colors = { "0xff112233", "0xff445566" }, angle = 45 } } } })'));
        verify(lua.includes('hl.animation({ leaf = "fade", enabled = false, speed = 1, bezier = "wind" })'));
        compare(p.wrong, ["input:touchpad:tap-to-click", "bogus"]);
        // Taken out: the animation goes back to what it inherits.
        const back = Logic.plan(Logic.settingsFrom({}), Object.assign(ownState(), { leaves: ["fade"] }));
        verify(back.command[4].includes('hl.animation({ leaf = "fade", enabled = true, speed = 8, bezier = "default" })'));
        compare(back.state.leaves, []);
        compare(Logic.plan(Logic.settingsFrom({}), Logic.parseState("")).command, null);
    }

    function test_pieces() {
        const many = [];
        for (let i = 0; i < 300; i++)
            many.push({ name: `decoration:some_long_option_name_${i}`, value: i });
        const settings = Logic.settingsFrom({ options: many });
        const s = Logic.parseState("");
        many.forEach(o => s.options[o.name] = { kind: "int", value: 1 });
        for (const command of [Logic.readCommand(Logic.unread(settings, Logic.parseState(""))), Logic.plan(settings, s).command, Logic.storeCommand("/x", s)]) {
            verify(command.length > 5 && command.length <= 64);
            verify(command.every(a => typeof a === "string" && a.length <= 4096));
        }
        compare(Logic.storeCommand("/x", s).slice(5).join(""), JSON.stringify(s));
        compare(Logic.evalResult("ok\n\nok\n").ok, true);
        compare(Logic.evalResult("").ok, false);
    }

    function test_state() {
        const s = ownState();
        compare(Logic.parseState(JSON.stringify(s)).options, s.options);
        compare(Logic.parseState("garbage").options, {});
        compare(Logic.parseState('{"options":{"debug:logs":{"kind":"bool","value":true},"decoration:blur:size":{"kind":"int","value":"x"}}}').options, {});
    }

    function test_evalResult() {
        compare(Logic.evalResult("ok\n"), { ok: true, refused: [] });
        compare(Logic.evalResult("error: x:1: error setting 'decoration.blur.size': value 9999 is more than the maximum of 100").refused, ["decoration.blur.size"]);
        compare(Logic.evalResult('error: hl.animation("windows"): unknown style').refused, ["windows"]);
        compare(Logic.evalResult("unknown request").refused, []);
    }

    function test_settingsValues() {
        const percent = { option: "decoration:active_opacity", kind: "number", min: 10, max: 100, factor: 100 };
        compare(Logic.shownValue(percent, 0.85), 85);
        compare(Logic.shownValue(percent, undefined), undefined);
        compare(Logic.storedValue(percent, 85), { value: 0.85, error: "" });
        compare(Logic.storedValue(percent, "5").error, "settings.error.range");
        compare(Logic.storedValue(percent, "x").error, "settings.error.number");
        const focus = { option: "input:follow_mouse", kind: "choice", options: ["0", "1"], int: true };
        compare(Logic.shownValue(focus, 1), "1");
        compare(Logic.storedValue(focus, "0"), { value: 0, error: "" });
        compare(Logic.storedValue(focus, "7").error, "settings.error.option");
        compare(Logic.shownValue({ option: "input:accel_profile", kind: "choice", options: [] }, "[[EMPTY]]"), "adaptive");
        compare(Logic.storedValue({ kind: "toggle" }, 1).error, "settings.error.type");
    }

    function test_withEntry() {
        const list = [{ name: "a", value: 1 }, { name: "b", value: 2 }];
        compare(Logic.withEntry(list, "name", "a", { name: "a", value: 3 }), [{ name: "a", value: 3 }, { name: "b", value: 2 }]);
        compare(Logic.withEntry(list, "name", "c", { name: "c", value: 3 }).length, 3);
        compare(Logic.withEntry(list, "name", "a", null), [{ name: "b", value: 2 }]);
        compare(Logic.withEntry(list, "name", "z", null), list);
    }
}
