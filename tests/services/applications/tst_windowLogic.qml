import QtQuick
import QtTest
import "../../../services/applications/windowLogic.js" as Logic

// Open windows grouped by application (P5-009).
TestCase {
    name: "WindowLogic"

    readonly property var windows: [
        { id: 1, appId: "firefox", title: "A", activated: false, screens: ["DP-1"] },
        { id: 2, appId: "kitty", title: "shell", activated: true, screens: ["DP-1"] },
        { id: 3, appId: "firefox", title: "B", activated: false, screens: ["HDMI-A-1"] },
        { id: 4, appId: "firefox", title: "C", activated: false, screens: ["DP-1"] }
    ]

    function test_groupedInFirstAppearanceOrder() {
        const g = Logic.groups(windows, "", true);
        compare(g.map(x => x.key), ["firefox", "kitty"]);
        compare(g[0].windows.map(w => w.id), [1, 3, 4]);
        compare([g[0].active, g[1].active], [false, true]);
    }

    function test_thisMonitorOnly() {
        const g = Logic.groups(windows, "DP-1", true);
        compare(g[0].windows.map(w => w.id), [1, 4]);
        compare(Logic.groups(windows, "eDP-1", true), []);
    }

    function test_ungrouped() {
        const g = Logic.groups(windows, "DP-1", false);
        compare(g.map(x => x.key), ["firefox#1", "kitty#2", "firefox#4"]);
        compare(g[2].appId, "firefox");
    }

    function test_nextWindow() {
        compare(Logic.nextWindow({ windows: [{ id: 5, activated: false }, { id: 6, activated: false }] }), 5);
        compare(Logic.nextWindow({ windows: [{ id: 5, activated: true }, { id: 6, activated: false }] }), 6);
        compare(Logic.nextWindow({ windows: [{ id: 5, activated: false }, { id: 6, activated: true }] }), 5);
        compare(Logic.nextWindow({ windows: [] }), -1);
        compare(Logic.nextWindow(null), -1);
    }

    function test_badInput() {
        compare(Logic.groups(null, "", true), []);
        compare(Logic.groups([{ id: 1 }], "", true)[0].key, "");
    }

    function test_fallbackName() {
        compare(Logic.fallbackName("org.gnome.Nautilus"), "Nautilus");
        compare(Logic.fallbackName("kitty"), "Kitty");
        compare(Logic.fallbackName(""), "");
    }
}
