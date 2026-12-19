import QtQuick
import QtTest
import "../../../services/activity/activityLogic.js" as Logic

TestCase {
    name: "ActivityLogic"

    readonly property var icons: ["gamepad", "star", "terminal"]

    function test_checkProfile() {
        const c = Logic.checkProfile({ name: " Juego ", icon: "gamepad", visual: "compact", palette: "intense", dnd: "on", action: "gaming" }, icons);
        compare(c.error, "");
        compare(c.profile, { name: "Juego", icon: "gamepad", visual: "compact", layout: "", palette: "intense", dnd: "on", action: "gaming" });
        compare(Logic.checkProfile({ name: "A" }, icons).profile, { name: "A", icon: "star", visual: "", layout: "", palette: "", dnd: "", action: "" });
        compare(Logic.checkProfile({ name: "" }, icons).error, "activity.error.name");
        compare(Logic.checkProfile({ name: "x".repeat(41) }, icons).error, "activity.error.name");
        compare(Logic.checkProfile({ name: "A", visual: "custom" }, icons).error, "activity.error.part");
        compare(Logic.checkProfile({ name: "A", palette: "nope" }, icons).error, "activity.error.part");
        compare(Logic.checkProfile({ name: "A", dnd: true }, icons).error, "activity.error.part");
        compare(Logic.checkProfile({ name: "A", action: "Bad Key" }, icons).error, "activity.error.part");
        compare(Logic.checkProfile({ name: "A", icon: "nope" }, icons).profile.icon, "star");
    }

    function test_profilesOf() {
        const r = Logic.profilesOf([{ name: "Juego" }, { name: "juego" }, { name: "" }, null, { name: "Trabajo" }], icons);
        compare(r.profiles.map(p => p.name), ["Juego", "Trabajo"]);
        compare(r.errors.length, 3);
        compare(Logic.profilesOf("x", icons).profiles, []);
    }

    function test_checkProfiles() {
        compare(Logic.checkProfiles([{ name: "A" }, { name: "B" }], icons).error, "");
        compare(Logic.checkProfiles([{ name: "A" }, { name: "a" }], icons).error, "activity.error.taken");
        compare(Logic.checkProfiles([{ name: "A", dnd: "maybe" }], icons).error, "activity.error.part");
        compare(Logic.checkProfiles({}, icons).error, "settings.error.type");
    }

    function test_rules() {
        compare(Logic.checkRules([{ app: "steam", profile: "Juego" }]).value, [{ app: "steam", profile: "Juego", restore: true, enabled: false }]);
        compare(Logic.checkRules([{ app: "", profile: "Juego" }]).error, "activity.error.app");
        compare(Logic.checkRules([{ app: "steam", profile: "" }]).error, "activity.error.ruleProfile");
        const profiles = [{ name: "Juego" }];
        compare(Logic.activeRules([
            { app: "steam", profile: "Juego", enabled: true },
            { app: "code", profile: "Juego" },
            { app: "x", profile: "Nadie", enabled: true }
        ], profiles).map(r => r.app), ["steam"]);
    }

    function test_matches() {
        verify(Logic.matches("steam", "steam"));
        verify(Logic.matches("Steam.desktop", "steam"));
        verify(Logic.matches("firefox", "org.mozilla.firefox"));
        verify(Logic.matches("org.mozilla.firefox.desktop", "firefox"));
        verify(!Logic.matches("fire", "firefox"));
        verify(!Logic.matches("", "x"));
    }

    function test_step() {
        const rules = [
            { app: "steam", profile: "Juego", restore: true, enabled: true },
            { app: "code", profile: "Trabajo", restore: false, enabled: true }
        ];
        // Nothing open: nothing happens.
        let r = Logic.step(null, rules, ["kitty"], "Estudio");
        compare(r.switchTo, null);
        // Steam opens: Juego, going back to Estudio later.
        r = Logic.step(r.state, rules, ["kitty", "steam"], "Estudio");
        compare(r.switchTo, "Juego");
        // Still open: nothing more.
        r = Logic.step(r.state, rules, ["steam"], "Juego");
        compare(r.switchTo, null);
        // Code opens too: Steam's rule comes first, nothing changes.
        r = Logic.step(r.state, rules, ["steam", "code"], "Juego");
        compare(r.switchTo, null);
        // Steam closes, Code's rule takes over; Estudio is still where to go back.
        r = Logic.step(r.state, rules, ["code"], "Juego");
        compare(r.switchTo, "Trabajo");
        compare(r.state.back, "Estudio");
        // Code closes: its rule does not go back.
        r = Logic.step(r.state, rules, [], "Trabajo");
        compare(r.switchTo, null);
        compare(r.state.rule, "");
    }

    function test_stepRestore() {
        const rules = [{ app: "steam", profile: "Juego", restore: true, enabled: true }];
        let r = Logic.step(null, rules, ["steam"], "");
        compare(r.switchTo, "Juego");
        r = Logic.step(r.state, rules, [], "Juego");
        compare(r.switchTo, "");
    }

    function test_manual() {
        const rules = [{ app: "steam", profile: "Juego", restore: true, enabled: true }];
        let r = Logic.step(null, rules, ["steam"], "Estudio");
        // The user picks Trabajo by hand while Steam is open.
        let s = Logic.manual(r.state);
        r = Logic.step(s, rules, ["steam"], "Trabajo");
        compare(r.switchTo, null);
        r = Logic.step(r.state, rules, [], "Trabajo");
        compare(r.switchTo, null);
        compare(Logic.manual(null), Logic.initialState());
    }

    function test_restoreParts() {
        compare(Logic.restoreParts({ visual: "glass", layout: "", palette: "normal", dnd: "off" }, { visual: "compact", layout: "A", palette: "normal", dnd: "on" }),
            { visual: "glass", dnd: "off" });
        compare(Logic.restoreParts(null, {}), {});
    }

    function test_freeName() {
        compare(Logic.freeName([{ name: "Juego" }], "Trabajo"), "Trabajo");
        compare(Logic.freeName([{ name: "Juego" }, { name: "juego 2" }], "Juego"), "Juego 3");
        compare(Logic.freeName([], ""), "Profile");
    }

    function test_rename() {
        const r = Logic.rename([{ name: "Juego" }, { name: "Trabajo" }], [{ app: "steam", profile: "juego" }, { app: "code", profile: "Trabajo" }], "Juego", "Juego", " Gaming ");
        compare(r.error, "");
        compare(r.profiles.map(p => p.name), ["Gaming", "Trabajo"]);
        compare(r.rules.map(x => x.profile), ["Gaming", "Trabajo"]);
        compare(r.active, "Gaming");
        compare(Logic.rename([{ name: "A" }, { name: "B" }], [], "", "A", "b").error, "activity.error.taken");
        compare(Logic.rename([{ name: "A" }], [], "", "A", "a").error, "");
        compare(Logic.rename([{ name: "A" }], [], "", "A", " ").error, "activity.error.name");
    }
}
