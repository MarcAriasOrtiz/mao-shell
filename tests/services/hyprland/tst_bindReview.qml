import QtQuick
import QtTest
import "../../../services/hyprland/shortcutLogic.js" as Shortcuts

// Bind review (P4-029) with a fake bind list and fake configuration files.
TestCase {
    name: "BindReview"

    readonly property string liveJson: JSON.stringify([
        { modmask: 64, key: "q", dispatcher: "HL.Dispatcher(exec_cmd)", arg: "7", submap: "", mouse: false, release: false },
        { modmask: 72, key: "D", dispatcher: "HL.Dispatcher(global)", arg: "40", submap: "", mouse: false, release: false },
        { modmask: 64, key: "C", dispatcher: "HL.Dispatcher(close)", arg: "10", submap: "" },
        { modmask: 64, key: "C", dispatcher: "HL.Dispatcher(global)", arg: "12", submap: "" },
        { modmask: 64, key: "mouse:272", dispatcher: "HL.Dispatcher(drag)", arg: "1", submap: "", mouse: true },
        { modmask: 65, key: "S", dispatcher: "global", arg: "mao-shell:launcher", submap: "" },
        { modmask: 0, key: "Print", dispatcher: "exec", arg: "grim", submap: "resize" },
        { modmask: 0, key: "Print", dispatcher: "exec", arg: "x", submap: "resize", release: true },
        "garbage"
    ])

    readonly property string mainLua: `
-- require("configs.old")
local mainMod = "SUPER" -- the main key
local alt = mainMod .. " + ALT"
require("configs.keybindings")
require "theme.theme"
hl.bind(alt .. " + D", hl.dsp.global("mao-shell:dashboard"))
hl.bind(mainMod .. " + C", hl.dsp.global('mao-shell:panel-clock'), { repeating = false })
-- hl.bind("SUPER + X", hl.dsp.global("mao-shell:power-menu"))
hl.bind(someTable.key, hl.dsp.global("mao-shell:settings"))
hl.bind("SUPER + Q", hl.dsp.exec_cmd("kitty"))
hl.bind("SUPER + W", hl.dsp.global("mao-shell:power-menu"))
`

    function test_combos() {
        compare(Shortcuts.modsFromMask(72), ["SUPER", "ALT"]);
        compare(Shortcuts.combo(["ALT", "SUPER"], "d"), "SUPER + ALT + D");
        compare(Shortcuts.combo([], "Print"), "Print");
        compare(Shortcuts.parseCombo("SUPER + ALT + D"), "SUPER + ALT + D");
        compare(Shortcuts.parseCombo("ALT SUPER, d"), "SUPER + ALT + D");
        compare(Shortcuts.parseCombo("CONTROL + SHIFT + mouse:272"), "CTRL + SHIFT + mouse:272");
        compare(Shortcuts.parseCombo("HYPER + D"), "");
        compare(Shortcuts.parseCombo(""), "");
        compare(Shortcuts.dispatcherName("HL.Dispatcher(exec_cmd)"), "exec_cmd");
        compare(Shortcuts.dispatcherName("exec"), "exec");
    }

    function test_parseBinds() {
        const binds = Shortcuts.parseBinds(liveJson);
        compare(binds.length, 8);
        compare(binds[0], { combo: "SUPER + Q", submap: "", dispatcher: "exec_cmd", arg: "7", mouse: false, release: false, description: "" });
        compare(binds[5].combo, "SUPER + SHIFT + S");
        compare(Shortcuts.parseBinds("not json"), null);
        compare(Shortcuts.parseBinds("{}"), null);
    }

    function test_scanLua() {
        const scan = Shortcuts.scanLua(mainLua);
        compare(scan.requires, ["configs.keybindings", "theme.theme"]);
        compare(scan.binds, [
            { combo: "SUPER + ALT + D", name: "dashboard" },
            { combo: "SUPER + C", name: "panel-clock" },
            { combo: "", name: "settings" },
            { combo: "SUPER + W", name: "power-menu" }
        ]);
        compare(Shortcuts.requirePath("configs.keybindings"), "configs/keybindings.lua");
        compare(Shortcuts.requirePath("../etc"), "");
        compare(Shortcuts.stripLuaComments('local a = "x--y" -- note'), 'local a = "x--y" ');
    }

    function test_conflicts() {
        const groups = Shortcuts.conflicts(Shortcuts.parseBinds(liveJson));
        compare(groups.length, 1);
        compare(groups[0].combo, "SUPER + C");
        compare(groups[0].binds.map(b => b.dispatcher), ["close", "global"]);
    }

    function test_overview() {
        const rows = Shortcuts.overview(Shortcuts.SHORTCUTS, Shortcuts.parseBinds(liveJson), Shortcuts.scanLua(mainLua).binds);
        const byName = {};
        for (const r of rows)
            byName[r.name] = r;
        compare(byName.dashboard, { name: "dashboard", qualified: "mao-shell:dashboard", combos: ["SUPER + ALT + D"], state: "bound" });
        compare(byName["panel-clock"].state, "conflict");
        compare(byName.launcher, { name: "launcher", qualified: "mao-shell:launcher", combos: ["SUPER + SHIFT + S"], state: "bound" });
        compare(byName["power-menu"].state, "inactive");
        compare(byName["power-menu"].combos, ["SUPER + W"]);
        compare(byName.settings, { name: "settings", qualified: "mao-shell:settings", combos: [], state: "inactive" });
        compare(byName["panel-close"].state, "unbound");
        compare(Shortcuts.overview(Shortcuts.SHORTCUTS, [], []).every(r => r.state === "unbound"), true);
    }
}
