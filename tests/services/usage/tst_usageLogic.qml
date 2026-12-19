import QtQuick
import QtTest
import "../../../services/usage/usageLogic.js" as Logic

TestCase {
    name: "UsageLogic"

    function test_days() {
        compare(Logic.dayKey(new Date(2026, 0, 5, 23, 59)), "2026-01-05");
        compare(Logic.daysBefore("2026-03-01", 1), "2026-02-28");
        compare(Logic.daysBefore("2026-01-01", 6), "2025-12-26");
        compare(Logic.daysBefore("2026-12-19", 0), "2026-12-19");
    }

    function test_record() {
        let d = Logic.empty();
        const before = JSON.stringify(d);
        d = Logic.record(d, "app", "firefox", "2026-12-19");
        compare(before, JSON.stringify(Logic.empty()));
        d = Logic.record(d, "app", "firefox", "2026-12-19");
        d = Logic.record(d, "panel", "dashboard", "2026-12-18");
        compare(d.days["2026-12-19"].app, { firefox: 2 });
        compare(d.total.app, { firefox: 2 });
        compare(d.total.panel, { dashboard: 1 });
        // Invalid kinds, ids and days change nothing.
        compare(Logic.record(d, "nope", "x", "2026-12-19"), d);
        compare(Logic.record(d, "app", "", "2026-12-19"), d);
        compare(Logic.record(d, "app", "__proto__", "2026-12-19"), d);
        compare(Logic.record(d, "app", "a\nb", "2026-12-19"), d);
        compare(Logic.record(d, "app", "x", "19-12-2026"), d);
        verify(Logic.record(null, "action", "gaming", "2026-12-19").total.action.gaming === 1);
    }

    function test_prune() {
        let d = Logic.record(Logic.empty(), "app", "old", "2026-11-01");
        d = Logic.record(d, "app", "new", "2026-12-19");
        // Days older than 30 go; the total keeps them.
        compare(Object.keys(d.days), ["2026-12-19"]);
        compare(d.total.app, { old: 1, new: 1 });
        d = Logic.record(Logic.empty(), "app", "a", "2026-11-20");
        d = Logic.record(d, "app", "a", "2026-12-19");
        compare(Object.keys(d.days).sort(), ["2026-11-20", "2026-12-19"]);
        d = Logic.record(d, "app", "a", "2026-12-20");
        compare(Object.keys(d.days).sort(), ["2026-12-19", "2026-12-20"]);
    }

    function test_top() {
        let d = Logic.empty();
        const use = (kind, id, day, n) => {
            for (let i = 0; i < n; ++i)
                d = Logic.record(d, kind, id, day);
        };
        use("app", "code", "2026-12-19", 3);
        use("app", "firefox", "2026-12-12", 5);
        use("app", "steam", "2026-11-25", 2);
        use("app", "brave", "2026-12-19", 3);
        compare(Logic.top(d, "app", "7", "2026-12-19", 10), [{ id: "brave", count: 3 }, { id: "code", count: 3 }]);
        compare(Logic.top(d, "app", "30", "2026-12-19", 10).map(e => e.id), ["firefox", "brave", "code", "steam"]);
        compare(Logic.top(d, "app", "all", "2026-12-19", 2), [{ id: "firefox", count: 5 }, { id: "brave", count: 3 }]);
        compare(Logic.top(d, "panel", "all", "2026-12-19", 10), []);
        compare(Logic.top(d, "app", "365", "2026-12-19", 10), []);
        compare(Logic.top(null, "app", "all", "2026-12-19", 10), []);
    }

    function test_bounded() {
        let d = Logic.empty();
        for (let i = 0; i <= Logic.MAX_IDS; ++i)
            d = Logic.record(d, "app", `a${i}`, "2026-12-19");
        compare(Object.keys(d.total.app).length, Logic.MAX_IDS);
    }

    function test_parse() {
        let d = Logic.record(Logic.empty(), "action", "gaming", "2026-12-19");
        const back = Logic.parse(Logic.serialize(d), "2026-12-19");
        verify(back.ok);
        compare(back.data, d);
        compare(Logic.parse("nope", "2026-12-19"), { ok: false, data: Logic.empty() });
        compare(Logic.parse('{"version":9}', "2026-12-19").ok, false);
        const dirty = Logic.parse(JSON.stringify({ version: 1,
            days: { "2026-12-19": { app: { good: 2, bad: -1, zero: 0, frac: 1.5 }, panel: [1] }, "nope": {}, "2020-01-01": { app: { old: 1 } } },
            total: { app: { good: 2, "": 3 }, action: "x" } }), "2026-12-19");
        verify(dirty.ok);
        compare(Object.keys(dirty.data.days), ["2026-12-19"]);
        compare(dirty.data.days["2026-12-19"], { app: { good: 2 }, action: {}, panel: {} });
        compare(dirty.data.total, { app: { good: 2 }, action: {}, panel: {} });
    }
}
