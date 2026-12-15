import QtQuick
import QtTest
import "../../../services/theme/appearanceLogic.js" as Logic
import "../../../services/theme/themeLogic.js" as Theme

TestCase {
    name: "AppearanceLogic"

    function test_profiles() {
        compare(Logic.profileOf(undefined), "balanced");
        compare(Logic.profileOf({ profile: "nope" }), "balanced");
        compare(Logic.effective(undefined), { opacity: 88, blur: true, cards: "filled", density: "comfortable", motion: "full" });
        compare(Logic.effective({ profile: "glass" }).opacity, 60);
        compare(Logic.effective({ profile: "minimal" }).blur, false);
        compare(Logic.effective({ profile: "compact" }).density, "compact");
        // Custom: checked values, the default profile's for invalid ones.
        compare(Logic.effective({ profile: "custom", custom: { opacity: 30, blur: "x", cards: "transparent" } }),
            { opacity: 50, blur: true, cards: "transparent", density: "comfortable", motion: "full" });
    }

    function test_customizeAndChoose() {
        // A detail on a profile: Custom with that profile's values and the change.
        const glass = { profile: "glass", custom: { opacity: 70 } };
        compare(Logic.customize(glass, "density", "compact"),
            { profile: "custom", custom: { opacity: 60, blur: true, cards: "transparent", density: "compact", motion: "full" } });
        compare(Logic.customize(glass, "opacity", 101).custom.opacity, 100);
        compare(Logic.customize(glass, "motion", "slow"), null);
        compare(Logic.customize(glass, "nope", 1), null);
        // Another profile keeps the custom values.
        const custom = Logic.customize(glass, "opacity", 72);
        const chosen = Logic.choose(custom, "minimal");
        compare(chosen.profile, "minimal");
        compare(chosen.custom.opacity, 72);
        compare(Logic.effective(Logic.choose(chosen, "custom")).opacity, 72);
        compare(Logic.choose(custom, "nope"), null);
    }

    function test_migration() {
        compare(Logic.fromDashboardBackground({ dashboard: { background: "filled", width: 0 } }), { dashboard: { width: 0 } });
        const moved = Logic.fromDashboardBackground({ dashboard: { background: "transparent" } });
        compare(moved.dashboard, {});
        compare(moved.appearance.profile, "custom");
        compare(Logic.effective(moved.appearance).cards, "transparent");
        compare(Logic.fromDashboardBackground({ language: "es" }), { language: "es" });
    }

    function test_tokens() {
        const base = Theme.buildTokens(null, {}).tokens;
        const glass = Theme.buildTokens(null, { appearance: Logic.effective({ profile: "glass" }) }).tokens;
        compare(glass.surfaceOpacity, 0.6);
        const minimal = Theme.buildTokens(null, { appearance: Logic.effective({ profile: "minimal" }) }).tokens;
        compare(minimal.blurEnabled, false);
        compare(minimal.surfaceOpacity, 1);
        compare(minimal.motion, "reduced");
        const compact = Theme.buildTokens(null, { appearance: Logic.effective({ profile: "compact" }) }).tokens;
        verify(compact.spacingMd < base.spacingMd);
        verify(compact.barThickness < base.barThickness);
        verify(compact.panelDuration < base.panelDuration);
        compare(compact.panelCloseDuration, Math.round(compact.panelDuration * 0.37));
        // Accessibility wins: high contrast is opaque without blur.
        const contrast = Theme.buildTokens(null, { highContrast: true, appearance: Logic.effective({ profile: "glass" }) }).tokens;
        compare(contrast.surfaceOpacity, 1);
        compare(contrast.blurEnabled, false);
        // Animations off stays off with any profile.
        compare(Theme.buildTokens(null, { animations: false, appearance: Logic.effective({ profile: "compact" }) }).tokens.motion, "off");
    }
}
