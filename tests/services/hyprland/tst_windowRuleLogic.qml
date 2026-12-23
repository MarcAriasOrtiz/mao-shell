import QtQuick
import QtTest
import "../../../services/hyprland/windowRuleLogic.js" as Logic

// Window rules of Hyprland from Settings (P5-016).
TestCase {
    name: "WindowRuleLogic"

    function rule(name, cls, props, title) {
        return { name: name, enabled: true, match: { class: cls, title: title ?? "" }, props: props };
    }

    function test_checkValue() {
        compare(Logic.checkValue("no_blur", true), true);
        compare(Logic.checkValue("no_blur", "yes"), undefined);
        compare(Logic.checkValue("rounding", 40), 40);
        compare(Logic.checkValue("rounding", 41), undefined);
        compare(Logic.checkValue("opacity", 0.857), 0.86);
        compare(Logic.checkValue("opacity", 1.2), undefined);
        compare(Logic.checkValue("border_color", "#88475A"), "#88475a");
        compare(Logic.checkValue("border_color", "red"), undefined);
        compare(Logic.checkValue("idle_inhibit", "fullscreen"), "fullscreen");
        compare(Logic.checkValue("idle_inhibit", "bogus"), undefined);
        compare(Logic.checkValue("size", "50% 60%"), "50% 60%");
        compare(Logic.checkValue("size", "800x600"), undefined);
        compare(Logic.checkValue("workspace", "special:music"), "special:music");
        compare(Logic.checkValue("workspace", "3 silent"), "3 silent");
        compare(Logic.checkValue("workspace", '3" })'), undefined);
        compare(Logic.checkValue("monitor", "HDMI-A-1"), "HDMI-A-1");
        compare(Logic.checkValue("unknown_prop", true), undefined);
    }

    function test_check() {
        const ok = Logic.check([rule("general", ".+", { opacity: 0.9, opacity_inactive: 0.6 }), rule("kitty", "kitty", { no_blur: true })]);
        compare(ok.error, "");
        compare(ok.value.length, 2);
        compare(Logic.check([rule("a b", "kitty", {})]).error, "settings.error.windowRule");
        compare(Logic.check([rule("a", "", {})]).error, "settings.error.windowRule");
        compare(Logic.check([rule("a", "x\ny", {})]).error, "settings.error.windowRule");
        compare(Logic.check([rule("a", "kitty", { rounding: -1 })]).error, "settings.error.windowRule");
        // Inactive opacity needs the active one.
        compare(Logic.check([rule("a", "kitty", { opacity_inactive: 0.5 })]).error, "settings.error.windowRule");
        compare(Logic.check([rule("a", "kitty", {}), rule("a", "foot", {})]).error, "settings.error.windowRuleName");
        compare(Logic.check("x").error, "settings.error.type");
        const r = Logic.rulesFrom([rule("a", "kitty", {}), { name: "bad name" }, rule("a", "foot", {})]);
        compare(r.rules.length, 1);
        compare(r.dropped, 2);
    }

    function test_applyCommand() {
        const rules = [
            rule("kitty", "kitty", { no_blur: true, opacity: 0.85 }),
            rule("general", ".+", { opacity: 0.9, opacity_inactive: 0.6 }),
            rule("empty", "foot", {}),
            Object.assign(rule("off", "foot", { pin: true }), { enabled: false }),
            rule("steam", "^steam_app_\\d+$", { fullscreen: true, border_color: "#88475a", workspace: "3" }, 'a "b"')
        ];
        const r = Logic.applyCommand(rules, "g1", ["mao-g0-old"]);
        compare(r.names, ["mao-g1-general", "mao-g1-kitty", "mao-g1-steam"]);
        compare(r.command[0], "sh");
        compare(r.command.length, 5);
        compare(r.command[4], '(function() '
            + 'hl.window_rule({ name = "mao-g0-old", enabled = false }) '
            + 'hl.window_rule({ name = "mao-g1-general", match = { class = ".+" }, opacity = "0.9 0.6" }) '
            + 'hl.window_rule({ name = "mao-g1-kitty", match = { class = "kitty" }, opacity = "0.85", no_blur = true }) '
            + 'hl.window_rule({ name = "mao-g1-steam", match = { class = "^steam_app_\\\\d+$", title = "a \\"b\\"" }, border_color = "rgb(88475a)", fullscreen = true, workspace = "3" }) '
            + 'end)()');
        // Many rules: several evals, none too long for CommandRunner.
        const many = [];
        for (let i = 0; i < 100; i++)
            many.push(rule(`rule-${i}`, `some_long_application_name_${i}`, { no_blur: true, opacity: 0.85 }));
        const long = Logic.applyCommand(many, "g1", []);
        compare(long.names.length, 100);
        verify(long.command.length > 5 && long.command.length <= 64 && long.command.every(a => a.length <= 4096));
        verify(Logic.evalWorked("ok\n\nok\n"));
        verify(!Logic.evalWorked("ok\n\nerror: x"));
        verify(!Logic.evalWorked(""));
        // Nothing on and nothing before: nothing to do; only old ones: turned off.
        compare(Logic.applyCommand([rules[2]], "g2", []), null);
        compare(Logic.applyCommand([], "g2", ["mao-g1-kitty"]).names, []);
        verify(Logic.evalWorked("ok"));
        verify(Logic.isGeneral(rules[1]));
        verify(!Logic.isGeneral(rules[0]));
    }

    // What windowRuleReader.lua prints for the user's configuration (2026-12-22).
    readonly property string userOutput: [
        '{"name":"general-opacity","opacity":0.9,"match":{"class":".+"}}',
        '{"name":"kitty-no-blur","no_blur":true,"match":{"class":"kitty"},"opacity":0.85}',
        '{"name":"kenshi-fullscreen","match":{"class":"^steam_app_233860$"},"fullscreen":true}',
        '{"name":"dim inactive","match":{"class":"foot"},"opacity":"0.9 0.6 override","border_color":"rgba(88475aee)"}',
        '{"name":"suppress-maximize-events","match":{"class":".*"},"suppress_event":"maximize"}',
        '{"name":"fix-xwayland-drags","match":{"xwayland":true,"class":"^$","title":"^$"},"no_focus":true}',
        '{"name":"kitty-no-blur","match":{"class":"kitty"},"rounding":4}',
        'error configs.keybindings: something failed',
        'not json'
    ].join("\n")

    function test_parseUserRules() {
        const r = Logic.parseUserRules(userOutput);
        compare(r.errors, ["configs.keybindings: something failed"]);
        compare(r.rules.length, 7);
        compare(r.rules[0].rule, { name: "general-opacity", enabled: true, match: { class: ".+", title: "" }, props: { opacity: 0.9 } });
        verify(r.rules[0].importable);
        compare(r.rules[1].rule.props, { no_blur: true, opacity: 0.85 });
        compare(r.rules[2].rule.props, { fullscreen: true });
        compare(r.rules[3].rule.name, "dim-inactive");
        compare(r.rules[3].original, "dim inactive");
        compare(r.rules[3].rule.props, { opacity: 0.9, opacity_inactive: 0.6, border_color: "#88475a" });
        // Only properties mao-shell does not set: not importable.
        compare(r.rules[4].issues, ["prop:suppress_event"]);
        verify(!r.rules[4].importable);
        // A match on more than class and title: not importable.
        verify(r.rules[5].issues.includes("match:xwayland"));
        verify(!r.rules[5].importable);
        // The same name twice.
        compare(r.rules[6].rule.name, "kitty-no-blur-2");
    }

    function test_withImported() {
        const current = [rule("kitty-no-blur", "kitty", { rounding: 0 })];
        const chosen = Logic.parseUserRules(userOutput).rules.filter(r => r.importable).map(r => r.rule);
        const out = Logic.withImported(current, chosen);
        // The same name replaces mao-shell's rule in its place.
        compare(out.map(r => r.name), ["kitty-no-blur", "general-opacity", "kenshi-fullscreen", "dim-inactive", "kitty-no-blur-2"]);
        compare(out[0].props, { no_blur: true, opacity: 0.85 });
        compare(Logic.check(out).error, "");
    }
}
