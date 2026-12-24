import QtQuick
import QtTest
import "../../../modules/launcher/launcherLogic.js" as Logic

TestCase {
    name: "LauncherLogic"

    function test_width() {
        compare(Logic.width(1920, 45), 864);
        compare(Logic.width(1920, undefined), 864);
        compare(Logic.width(1920, 500), 1400);
        compare(Logic.width(1000, 1), 360);
        compare(Logic.width(200, 45), 200);
    }

    function test_rows() {
        compare(Logic.rows(100, 50, 2000), 8);
        compare(Logic.rows(3, 50, 2000), 3);
        compare(Logic.rows(0, 50, 2000), 1);
        compare(Logic.rows(100, 50, 220), 4);
        compare(Logic.rows(100, 50, -5), 1);
    }

    function test_modes() {
        compare(Logic.modeOf(""), "apps");
        compare(Logic.modeOf("firefox"), "apps");
        compare(Logic.modeOf("w fire"), "windows");
        compare(Logic.modeOf("c 2+2"), "calc");
        compare(Logic.modeOf("f notes"), "files");
        compare(Logic.modeOf("v link"), "clip");
        compare(Logic.modeOf("!uptime"), "cmd");
        compare(Logic.modeOf("w"), "apps");
        compare(Logic.queryOf("w fire fox"), "fire fox");
        compare(Logic.queryOf("!uptime"), "uptime");
        compare(Logic.queryOf("kitty"), "kitty");
        compare(Logic.switchText("kitty", "windows"), "w kitty");
        compare(Logic.switchText("w kitty", "calc"), "c kitty");
        compare(Logic.switchText("c 1+1", "apps"), "1+1");
        compare(Logic.switchText("", "cmd"), "!");
        compare(Logic.switchText("x", "nope"), "x");
        compare(Logic.cycleMode("apps", 1), "windows");
        compare(Logic.cycleMode("apps", -1), "cmd");
        compare(Logic.cycleMode("cmd", 1), "apps");
        compare(Logic.cycleMode("nope", 1), "windows");
        compare(Logic.windowQuery("w "), "");
        compare(Logic.windowQuery("kitty"), null);
    }

    function test_searchWindows() {
        const w = [{ id: 1, appId: "kitty", title: "nvim notes" }, { id: 2, appId: "brave", title: "Mail - Inbox" }];
        compare(Logic.searchWindows(w, "").length, 2);
        compare(Logic.searchWindows(w, "KITTY").map(x => x.id), [1]);
        compare(Logic.searchWindows(w, "inbox brave").map(x => x.id), [2]);
        compare(Logic.searchWindows(w, "zzz").length, 0);
        compare(Logic.searchWindows(undefined, "a").length, 0);
    }

    function test_quickApps() {
        const apps = [{ id: "a" }, { id: "b" }, { id: "c" }, { id: "d" }];
        compare(Logic.quickApps(apps, ["c", "x"], ["a", "c", "b"], 10).map(a => a.id), ["c", "a", "b"]);
        compare(Logic.quickApps(apps, [], ["d", "a"], 1).map(a => a.id), ["d"]);
        compare(Logic.quickApps(apps, undefined, undefined, 5).length, 0);
    }
}
