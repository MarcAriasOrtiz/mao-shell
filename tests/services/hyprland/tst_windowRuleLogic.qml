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
        compare(r.command[0], "hyprctl");
        compare(r.command[1], "eval");
        compare(r.command[2], '(function() '
            + 'hl.window_rule({ name = "mao-g0-old", enabled = false }) '
            + 'hl.window_rule({ name = "mao-g1-general", match = { class = ".+" }, opacity = "0.9 0.6" }) '
            + 'hl.window_rule({ name = "mao-g1-kitty", match = { class = "kitty" }, opacity = "0.85", no_blur = true }) '
            + 'hl.window_rule({ name = "mao-g1-steam", match = { class = "^steam_app_\\\\d+$", title = "a \\"b\\"" }, border_color = "rgb(88475a)", fullscreen = true, workspace = "3" }) '
            + 'end)()');
        // Nothing on and nothing before: nothing to do; only old ones: turned off.
        compare(Logic.applyCommand([rules[2]], "g2", []), null);
        compare(Logic.applyCommand([], "g2", ["mao-g1-kitty"]).names, []);
        verify(Logic.evalWorked("ok"));
        verify(Logic.isGeneral(rules[1]));
        verify(!Logic.isGeneral(rules[0]));
    }
}
