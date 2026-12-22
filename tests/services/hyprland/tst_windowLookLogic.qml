import QtQuick
import QtTest
import "../../../services/hyprland/windowLookLogic.js" as Logic

// Window look of Hyprland from Settings (P5-030).
TestCase {
    name: "WindowLookLogic"

    // What SAVE_ORIGINAL_SCRIPT keeps: one getoption JSON per line.
    readonly property string saved: [
        '{"option": "general:gaps_in", "css": "2 2 2 2", "set": true }',
        '{"option": "general:gaps_out", "css": "4 8 4 8", "set": true }',
        '{"option": "general:border_size", "int": 1, "set": true }',
        '{"option": "decoration:rounding", "int": 8, "set": true }',
        '{"option": "general:col.active_border", "gradient": "ff88475a 0deg", "set": true }',
        '{"option": "general:col.inactive_border", "gradient": "FFFF0000 ff00ff00 45deg", "set": true }'
    ].join("\n")

    function test_settingsFrom() {
        compare(Logic.settingsFrom(undefined), { paletteBorders: false, gapsIn: -1, gapsOut: -1, borderSize: -1, rounding: -1 });
        compare(Logic.settingsFrom({ gapsIn: 6, gapsOut: 61, borderSize: 2.5, rounding: "8", paletteBorders: true }),
            { paletteBorders: true, gapsIn: 6, gapsOut: -1, borderSize: -1, rounding: -1 });
        verify(!Logic.anySet(Logic.settingsFrom({})));
        verify(Logic.anySet(Logic.settingsFrom({ rounding: 0 })));
        verify(Logic.anySet(Logic.settingsFrom({ paletteBorders: true })));
    }

    function test_parseOriginal() {
        const o = Logic.parseOriginal(saved);
        compare(o.gapsIn, 2);
        compare(o.gapsOut, { top: 4, right: 8, bottom: 4, left: 8 });
        compare(o.borderSize, 1);
        compare(o.rounding, 8);
        compare(o.activeBorder, { colors: ["0xff88475a"], angle: 0 });
        compare(o.inactiveBorder, { colors: ["0xffff0000", "0xff00ff00"], angle: 45 });
        // A missing option: nothing usable.
        compare(Logic.parseOriginal(saved.split("\n").slice(1).join("\n")), null);
        compare(Logic.parseOriginal(""), null);
        compare(Logic.parseOriginal('{"option": "general:gaps_in", "css": "a b"}'), null);
    }

    function test_desired() {
        const o = Logic.parseOriginal(saved);
        const palette = { color0: "#464747", color3: "#88475A" };
        const d = Logic.desired(Logic.settingsFrom({ gapsOut: 12, rounding: 0 }), o, palette);
        compare(d.gapsIn, 2);
        compare(d.gapsOut, 12);
        compare(d.rounding, 0);
        // Borders stay Hyprland's own while paletteBorders is off.
        compare(d.inactiveBorder, o.inactiveBorder);
        const b = Logic.desired(Logic.settingsFrom({ paletteBorders: true }), o, palette);
        compare(b.activeBorder, { colors: ["0xff88475a"], angle: 0 });
        compare(b.inactiveBorder, { colors: ["0xff464747"], angle: 0 });
        // An invalid palette colour leaves the borders as they are.
        compare(Logic.desired(Logic.settingsFrom({ paletteBorders: true }), o, { color0: "red", color3: "#88475a" }).activeBorder, o.activeBorder);
    }

    function test_applyCommand() {
        compare(Logic.applyCommand({ gapsIn: 6, rounding: 10 }),
            ["hyprctl", "eval", "hl.config({ general = { gaps_in = 6 }, decoration = { rounding = 10 } })"]);
        compare(Logic.applyCommand({ gapsOut: { top: 4, right: 8, bottom: 4, left: 8 }, activeBorder: { colors: ["0xff88475a"], angle: 0 } }),
            ["hyprctl", "eval", 'hl.config({ general = { gaps_out = { top = 4, right = 8, bottom = 4, left = 8 }, col = { active_border = { colors = { "0xff88475a" }, angle = 0 } } } })']);
        // Nothing to apply, or a value that could carry Lua: refused.
        compare(Logic.applyCommand({}), null);
        compare(Logic.applyCommand({ gapsIn: -1 }), null);
        compare(Logic.applyCommand({ activeBorder: { colors: ['0xff000000" }) os.execute("x'], angle: 0 } }), null);
        compare(Logic.applyCommand({ rounding: "8; os.exit()" }), null);
    }

    function test_shownValue() {
        compare(Logic.shownValue(4), "4");
        compare(Logic.shownValue({ top: 4, right: 8, bottom: 4, left: 8 }), "4 8 4 8");
        compare(Logic.shownValue(null), "");
        verify(Logic.evalWorked("ok\n"));
        verify(!Logic.evalWorked("unknown request"));
    }
}
