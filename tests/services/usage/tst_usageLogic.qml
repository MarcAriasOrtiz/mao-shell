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
        compare(dirty.data.days["2026-12-19"], { app: { good: 2 }, action: {}, panel: {}, time: {}, rest: {} });
        compare(dirty.data.total, { app: { good: 2 }, action: {}, panel: {}, time: {}, rest: {} });
        compare(dirty.data.session, { key: "", start: 0, bucket: { app: {}, action: {}, panel: {}, time: {}, rest: {} } });
        const s = Logic.parse(JSON.stringify({ version: 1, days: {}, total: {}, session: { key: "k1", start: 5, bucket: { time: { code: 60, bad: "x" } } } }), "2026-12-19");
        compare(s.data.session, { key: "k1", start: 5, bucket: { app: {}, action: {}, panel: {}, time: { code: 60 }, rest: {} } });
    }

    // Screen time (user request 2026-12-20).
    function test_time() {
        let d = Logic.addTime(Logic.empty(), "code", 60, "2026-12-19");
        d = Logic.addTime(d, "code", 30, "2026-12-19");
        d = Logic.addTime(d, "brave-browser", 120, "2026-12-18");
        compare(d.total.time, { code: 90, "brave-browser": 120 });
        compare(Logic.top(d, "time", "7", "2026-12-19", 5), [{ id: "brave-browser", count: 120 }, { id: "code", count: 90 }]);
        compare(Logic.sum(d, "time", "all", "2026-12-19"), 210);
        compare(Logic.top(d, "time", "today", "2026-12-19", 5), [{ id: "code", count: 90 }]);
        compare(Logic.sum(d, "time", "today", "2026-12-18"), 120);
        // Stretches that are not whole seconds, too long or for no application change nothing.
        compare(Logic.addTime(d, "code", Logic.MAX_STRETCH + 1, "2026-12-19"), d);
        compare(Logic.addTime(d, "code", 0, "2026-12-19"), d);
        compare(Logic.addTime(d, "code", 1.5, "2026-12-19"), d);
        compare(Logic.addTime(d, "", 10, "2026-12-19"), d);
    }

    function test_session() {
        let d = Logic.addTime(Logic.empty(), "code", 60, "2026-12-19");
        // Before a session is known, nothing goes to it.
        compare(Logic.top(d, "time", "session", "2026-12-19", 5), []);
        d = Logic.startSession(d, "1797715799715622", 1797715799715);
        compare(d.session.start, 1797715799715);
        d = Logic.addTime(d, "code", 30, "2026-12-19");
        d = Logic.record(d, "app", "code", "2026-12-19");
        compare(Logic.top(d, "time", "session", "2026-12-19", 5), [{ id: "code", count: 30 }]);
        compare(Logic.top(d, "app", "session", "2026-12-19", 5), [{ id: "code", count: 1 }]);
        // The same session keeps its counts; a new one starts empty.
        compare(Logic.startSession(d, "1797715799715622", 1), d);
        const next = Logic.startSession(d, "1797800000000000", 1797800000000);
        compare(Logic.top(next, "time", "session", "2026-12-19", 5), []);
        compare(next.total.time.code, 90);
        compare(Logic.startSession(d, "", 1), d);
    }

    // Break time: the screen locked (user request 2026-12-20).
    function test_rest() {
        let d = Logic.startSession(Logic.empty(), "k", 1);
        d = Logic.addRest(d, 120, "2026-12-19");
        d = Logic.addRest(d, 60, "2026-12-19");
        compare(Logic.sum(d, "rest", "today", "2026-12-19"), 180);
        compare(Logic.sum(d, "rest", "session", "2026-12-19"), 180);
        compare(Logic.sum(d, "rest", "all", "2026-12-19"), 180);
        compare(Logic.sum(d, "time", "all", "2026-12-19"), 0);
        compare(Logic.addRest(d, Logic.MAX_STRETCH + 1, "2026-12-19"), d);
        compare(Logic.addRest(d, 0, "2026-12-19"), d);
    }

    function test_sessionShares() {
        const apps = [{ id: "code", count: 1800 }, { id: "brave", count: 900 }, { id: "kitty", count: 300 }, { id: "steam", count: 300 }];
        const p = Logic.sessionShares(apps, 600, 7200, 2);
        compare(p.map(x => [x.kind, x.id, x.seconds]), [["app", "code", 1800], ["app", "brave", 900], ["others", "", 600], ["rest", "", 600], ["idle", "", 3300]]);
        compare(p.reduce((n, x) => n + x.share, 0), 1);
        compare(p[0].share, 0.25);
        // Empty parts left out; no session yet: shares of the counted time.
        compare(Logic.sessionShares([{ id: "code", count: 60 }], 0, 0, 3).map(x => [x.kind, x.share]), [["app", 1]]);
        // A clock change: more counted than the session.
        compare(Logic.sessionShares([{ id: "code", count: 300 }], 100, 200, 3).map(x => x.share), [0.75, 0.25]);
        compare(Logic.sessionShares([], 0, 0, 3), []);
        compare(Logic.sessionShares(null, 0, 100, 3), [{ kind: "idle", id: "", seconds: 100, share: 1 }]);
    }

    function test_partColor() {
        compare(Logic.partColor({ kind: "app" }, 0), { role: "primary", strength: 1 });
        compare(Logic.partColor({ kind: "app" }, 1), { role: "primary", strength: 0.7 });
        compare(Logic.partColor({ kind: "others" }, 2), { role: "primary", strength: 0.45 });
        compare(Logic.partColor({ kind: "rest" }, 3), { role: "textMuted", strength: 1 });
        compare(Logic.partColor({ kind: "idle" }, 4), { role: "textDisabled", strength: 0.6 });
        compare(Logic.partColor(null, 0), { role: "textDisabled", strength: 0.6 });
    }

    function test_duration() {
        compare(Logic.duration(0), { hours: 0, minutes: 0 });
        compare(Logic.duration(59), { hours: 0, minutes: 0 });
        compare(Logic.duration(3600 * 2 + 5 * 60 + 30), { hours: 2, minutes: 5 });
        compare(Logic.duration("x"), { hours: 0, minutes: 0 });
    }

    function test_compactDuration() {
        compare(Logic.compactDuration(0), { amount: 0, unit: "m" });
        compare(Logic.compactDuration(30 * 60 + 59), { amount: 30, unit: "m" });
        compare(Logic.compactDuration(3599), { amount: 59, unit: "m" });
        compare(Logic.compactDuration(3600), { amount: 1, unit: "h" });
        compare(Logic.compactDuration(5400), { amount: 1.5, unit: "h" });
        compare(Logic.compactDuration(35999), { amount: 9.9, unit: "h" });
        compare(Logic.compactDuration(36000 + 3599), { amount: 10, unit: "h" });
        compare(Logic.compactDuration(3600 * 200), { amount: 99, unit: "h" });
        compare(Logic.compactDuration("x"), { amount: 0, unit: "m" });
    }
}
