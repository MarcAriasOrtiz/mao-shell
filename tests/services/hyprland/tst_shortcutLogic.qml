import QtQuick
import QtTest
import "../../../services/hyprland/shortcutLogic.js" as Shortcuts

TestCase {
    name: "ShortcutLogic"

    function test_builtInShortcutsAreValid() {
        for (const entry of Shortcuts.SHORTCUTS)
            compare(Shortcuts.validate(entry), "", entry.name);
        const names = Shortcuts.SHORTCUTS.map(e => e.name);
        compare(new Set(names).size, names.length);
    }

    function test_validate() {
        verify(Shortcuts.validate(null) !== "");
        verify(Shortcuts.validate({ name: "Bad Name", description: "x", action: "closePanel" }) !== "");
        verify(Shortcuts.validate({ name: "ok", description: "", action: "closePanel" }) !== "");
        verify(Shortcuts.validate({ name: "ok", description: "x", action: "explode" }) !== "");
        verify(Shortcuts.validate({ name: "ok", description: "x", action: "togglePanel", panel: "" }) !== "");
        compare(Shortcuts.validate({ name: "ok", description: "x", action: "togglePanel", panel: "clock" }), "");
    }

    function test_qualifiedName() {
        compare(Shortcuts.qualifiedName({ name: "panel-clock" }), "mao-shell:panel-clock");
    }
}
