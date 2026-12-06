import QtQuick
import QtTest
import "../../../modules/bar/widgets/updatesWidgetLogic.js" as Logic

TestCase {
    name: "UpdatesWidgetLogic"

    function test_state() {
        compare(Logic.state("unavailable", false, 0, 1), "unavailable");
        compare(Logic.state("ready", true, 4, 1), "failed");
        compare(Logic.state("ready", false, 4, 1), "pending");
        compare(Logic.state("ready", false, 0, 1), "none");
        compare(Logic.state("ready", false, 0, 0), "unknown");
        compare(Logic.state("initializing", false, 0, 0), "unknown");
    }

    function test_icons_differ() {
        const icons = ["none", "pending", "failed"].map(s => Logic.icon(s));
        compare(icons, ["updates", "updates-available", "updates-failed"]);
        compare(["none", "pending", "failed", "unknown"].map(s => Logic.tone(s)), ["success", "warning", "error", "muted"]);
    }

    function test_age() {
        const h = 3600000;
        const aur = { status: "ok", checkedAt: 10 * h, packages: [{ ageHours: 50 }, { ageHours: 3 }, { ageHours: null }] };
        compare(Logic.newestAge(aur, 10 * h), 3);
        compare(Logic.newestAge(aur, 12 * h), 5);
        compare(Logic.newestAge(Object.assign({}, aur, { status: "failed" }), 12 * h), null);
        compare(Logic.newestAge({ status: "ok", checkedAt: 1, packages: [{ ageHours: null }] }, 2), null);
        compare(Logic.newestAge(null, 2), null);
    }

    function test_ago() {
        compare(Logic.ago(-5), { key: "time.now", n: 0 });
        compare(Logic.ago(59.9), { key: "time.minutes", n: 59 });
        compare(Logic.ago(60), { key: "time.hours", n: 1 });
        compare(Logic.ago(47 * 60), { key: "time.hours", n: 47 });
        compare(Logic.ago(48 * 60), { key: "time.days", n: 2 });
    }

    function test_merged() {
        const a = { packages: [{ name: "zlib", from: "1", to: "2" }, { name: "both", from: "1", to: "2" }] };
        const b = { packages: [{ name: "both", from: "1", to: "2" }, { name: "app-bin", from: "1", to: "3" }] };
        compare(Logic.merged(a, b).map(p => [p.name, p.aur]), [["app-bin", true], ["both", false], ["zlib", false]]);
        compare(Logic.merged(null, null), []);
        compare(Logic.sourceKey({ status: "failed" }), "updates.source.failed");
        compare(Logic.sourceKey(null), "updates.source.unknown");
    }
}
