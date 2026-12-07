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
}
