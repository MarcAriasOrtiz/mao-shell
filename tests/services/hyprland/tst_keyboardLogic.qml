import QtQuick
import QtTest
import "../../../services/hyprland/keyboardLogic.js" as Logic

// Keyboard layouts from `hyprctl -j devices` (P5-008).
TestCase {
    name: "KeyboardLogic"

    function devices(keyboards) {
        return JSON.stringify({ mice: [], keyboards: keyboards });
    }

    function test_mainKeyboard() {
        const r = Logic.parseDevices(devices([
            { name: "power-button", layout: "us", variant: "", active_layout_index: 0, active_keymap: "English (US)", main: false },
            { name: "kb", layout: "es,us", variant: ",intl", active_layout_index: 1, active_keymap: "English (US, intl.)", main: true }
        ]));
        compare(r.keyboard, "kb");
        compare(r.layouts.map(l => l.label), ["ES", "US"]);
        compare(r.layouts[1].variant, "intl");
        compare(r.index, 1);
        compare(r.keymap, "English (US, intl.)");
    }

    function test_firstWithoutMain() {
        const r = Logic.parseDevices(devices([{ name: "a", layout: "es", active_layout_index: 0, active_keymap: "Spanish" }]));
        compare(r.keyboard, "a");
        compare(r.layouts.length, 1);
    }

    function test_sameCodeShowsVariant() {
        const r = Logic.parseDevices(devices([{ name: "a", layout: "us, us", variant: ",dvorak", main: true }]));
        compare(r.layouts.map(l => l.label), ["US", "US dvorak"]);
    }

    function test_badIndexFallsBack() {
        compare(Logic.parseDevices(devices([{ name: "a", layout: "es,us", active_layout_index: 7, main: true }])).index, 0);
        compare(Logic.parseDevices(devices([{ name: "a", layout: "es,us", active_layout_index: -1, main: true }])).index, 0);
    }

    function test_unusable() {
        compare(Logic.parseDevices("not json"), null);
        compare(Logic.parseDevices("{}"), null);
        compare(Logic.parseDevices(devices([])), null);
        compare(Logic.parseDevices(devices([{ name: "a", layout: "", main: true }])), null);
    }

    function test_commandAndEvents() {
        compare(Logic.switchCommand(), ["hyprctl", "switchxkblayout", "all", "next"]);
        verify(Logic.refreshesOn("activelayout"));
        verify(Logic.refreshesOn("configreloaded"));
        verify(!Logic.refreshesOn("workspace"));
    }

    // Chosen layouts (P5-029).
    readonly property string rules: "! model\n  pc105           Generic 105-key PC\n\n! layout\n  us              English (US)\n  es              Spanish\n  gb              English (UK)\n\n! variant\n  intl            us: English (US, intl., with dead keys)\n  extd            gb: English (UK, extended, Windows)\n  deadtilde       es: Spanish (dead tilde)\n\n! option\n  grp             Switching\n"

    function test_catalog() {
        const c = Logic.parseCatalog(rules);
        compare(c.layouts.map(l => l.code), ["us", "es", "gb"]);
        compare(c.variants.gb, [{ variant: "extd", name: "English (UK, extended, Windows)" }]);
        const all = Logic.choices(c);
        compare(all.length, 6);
        compare(all[0], { layout: "us", variant: "", name: "English (US)" });
        compare(all[1].variant, "intl");
        compare(Logic.search(all, "spanish", 10).map(x => x.variant), ["", "deadtilde"]);
        compare(Logic.search(all, "ingles", 10).length, 0);
        compare(Logic.search(all, "english uk", 10).map(x => x.variant), ["", "extd"]);
        compare(Logic.search(all, "", 2).length, 2);
        compare(Logic.nameOf(all, "gb", "extd"), "English (UK, extended, Windows)");
        compare(Logic.nameOf(all, "xx", "y"), "xx (y)");
        compare(Logic.known([{ layout: "es", variant: "" }, { layout: "zz", variant: "" }, { layout: "us", variant: "nope" }, { layout: "us", variant: "intl" }], c),
            [{ layout: "es", variant: "" }, { layout: "us", variant: "intl" }]);
    }

    function test_check() {
        compare(Logic.checkLayouts([{ layout: "es" }, { layout: "es", variant: "" }, { layout: "us", variant: "intl" }]),
            { value: [{ layout: "es", variant: "" }, { layout: "us", variant: "intl" }], error: "" });
        compare(Logic.checkLayouts("es").error, "settings.error.type");
        compare(Logic.checkLayouts([{ layout: "es\"; os.exit()" }]).error, "settings.error.keyboardLayout");
        compare(Logic.checkLayouts([{ layout: "es", variant: "a b" }]).error, "settings.error.keyboardLayout");
        compare(Logic.checkLayouts(["a", "b", "c", "d", "e"].map(l => ({ layout: l }))).error, "settings.error.tooMany");
        compare(Logic.chosenFrom([{ layout: "es" }, null, { layout: "BAD" }, { layout: "es" }, { layout: "a" }, { layout: "b" }, { layout: "c" }, { layout: "d" }]).map(e => e.layout), ["es", "a", "b", "c"]);
        compare(Logic.chosenFrom(undefined), []);
    }

    function test_commands() {
        const list = [{ layout: "es", variant: "" }, { layout: "us", variant: "intl" }];
        compare(Logic.options(list), { layout: "es,us", variant: ",intl" });
        compare(Logic.applyCommand(Logic.options(list), true), ["hyprctl", "eval", 'hl.config({ input = { kb_layout = "es,us", kb_variant = ",intl" } })']);
        compare(Logic.applyCommand({ layout: "es", variant: "" }, false), ["hyprctl", "--batch", "keyword input:kb_layout es ; keyword input:kb_variant "]);
        compare(Logic.applyCommand({ layout: 'es" })', variant: "" }, true), null);
        compare(Logic.switchToCommand(2), ["hyprctl", "switchxkblayout", "all", "2"]);
        verify(Logic.sameLayouts(list, [{ code: "es", variant: "" }, { code: "us", variant: "intl" }]));
        verify(!Logic.sameLayouts(list, [{ code: "es", variant: "" }]));
        compare(Logic.indexIn(list, { code: "us", variant: "intl" }), 1);
        compare(Logic.indexIn(list, { code: "fr", variant: "" }), -1);
        compare(Logic.indexIn(list, null), -1);
        verify(Logic.evalWorked("ok\n"));
        verify(!Logic.evalWorked("unknown request"));
        compare(Logic.parseOriginal('{"option": "input:kb_layout", "str": "es", "set": true }\n{"option": "input:kb_variant", "str": "", "set": true }\n'), { layout: "es", variant: "" });
        compare(Logic.parseOriginal("garbage"), null);
    }
}
