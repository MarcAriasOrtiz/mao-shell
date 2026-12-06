import QtQuick
import QtTest
import "../../../services/notifications/notificationLogic.js" as Logic

TestCase {
    name: "NotificationLogic"

    function test_enums() {
        compare(Logic.urgencyName(0), "low");
        compare(Logic.urgencyName(1), "normal");
        compare(Logic.urgencyName(2), "critical");
        compare(Logic.urgencyName(7), "normal");
        compare(Logic.closeReasonName(1), "expired");
        compare(Logic.closeReasonName(2), "dismissed");
        compare(Logic.closeReasonName(3), "closed");
        compare(Logic.closeReasonName(0), "closed");
    }

    function test_expiryMs() {
        compare(Logic.expiryMs(-1, "normal"), 5000);
        compare(Logic.expiryMs(-1, "low"), 5000);
        compare(Logic.expiryMs(-1, "critical"), 10000);
        compare(Logic.expiryMs(-5, "unknown"), 5000);
        compare(Logic.expiryMs(0, "normal"), 0);
        compare(Logic.expiryMs(800, "critical"), 800);
        compare(Logic.expiryMs(NaN, "normal"), 5000);
        compare(Logic.expiryMs(undefined, "critical"), 10000);
    }

    function test_isolated() {
        verify(Logic.isolated("1", "unix:path=/tmp/a", "unix:path=/run/user/1000/bus"));
        verify(!Logic.isolated("1", "unix:path=/run/user/1000/bus", "unix:path=/run/user/1000/bus"));
        verify(!Logic.isolated("", "unix:path=/tmp/a", "unix:path=/run/user/1000/bus"));
        verify(!Logic.isolated("1", "", "unix:path=/run/user/1000/bus"));
        verify(!Logic.isolated("1", "unix:path=/tmp/a", ""));
    }

    function test_parseHasOwner() {
        compare(Logic.parseHasOwner("b true\n"), true);
        compare(Logic.parseHasOwner("b false"), false);
        compare(Logic.parseHasOwner(""), null);
        compare(Logic.parseHasOwner("garbage"), null);
    }

    function test_ownerName() {
        compare(Logic.ownerName("PID=42\nComm=dunst\nExe=/usr/bin/dunst\n"), "dunst");
        compare(Logic.ownerName("PID=42\n"), "");
        compare(Logic.ownerName(undefined), "");
    }

    function test_history() {
        let h = [];
        h = Logic.record(h, { id: 1, summary: "a", time: 10 }, 3);
        h = Logic.record(h, { id: 2, summary: "b", time: 20 }, 3);
        compare(h.map(e => e.id), [2, 1]);
        compare(h[0].read, false);
        compare(h[0].closed, null);
        h = Logic.record(h.map(e => Object.assign({}, e, { read: true })), { id: 1, summary: "a2", time: 99 }, 3);
        compare(h.map(e => [e.id, e.summary, e.time, e.read]), [[1, "a2", 10, false], [2, "b", 20, true]]);
        h = Logic.record(h, { id: 3, time: 30 }, 3);
        h = Logic.record(h, { id: 4, time: 40 }, 3);
        compare(h.map(e => e.id), [4, 3, 1]);
        h = Logic.close(h, 3, "expired");
        compare(h.map(e => e.closed), [null, "expired", null]);
        compare(Logic.close(undefined, 1, "x"), []);
    }

    function test_untrusted() {
        compare(Logic.text("a\u0007b\u202ec\nd", 100, false), "a b c d");
        compare(Logic.text("a\nb", 100, true), "a\nb");
        compare(Logic.text("x".repeat(300), 10, false).length, 10);
        compare(Logic.text(undefined, 10, false), "");
        compare(Logic.safeImage("http://x/y.png"), "");
        compare(Logic.safeImage("image://icon/a"), "image://icon/a");
        compare(Logic.safeImage("/tmp/a b#.png"), "file:///tmp/a%20b%23.png");
        compare(Logic.safeImage("file://host/x"), "");
        compare(Logic.actions([{ identifier: "a", text: "A" }, 2, 3, 4, 5, 6, 7, 8].map(x => x)).length, 6);
    }

    function test_groups_rows() {
        const list = [{ appName: "a", n: 1 }, { appName: "b", n: 2 }, { appName: "a", n: 3 }];
        compare(Logic.groups(list).map(g => [g.app, g.items.map(i => i.n)]), [["a", [1, 3]], ["b", [2]]]);
        compare(Logic.rows(list, []).map(r => r.header ? r.app + r.count : r.entry.n), ["a2", 1, "b1", 2]);
        compare(Logic.rows(list, ["a"]).map(r => r.header ? r.app + r.count : r.entry.n), ["a2", 1, 3, "b1", 2]);
        compare(Logic.groups([{ appName: "__proto__" }, { appName: "constructor" }]).length, 2);
    }

    function test_disk() {
        const day = 86400000;
        const now = 100 * day;
        const list = [{ id: 4, appName: "a", summary: "s", body: "b", urgency: "low", time: now - day, read: true, closed: null },
            { id: 5, appName: "a", summary: "old", body: "", urgency: "low", time: now - 8 * day, read: true, closed: "expired" }];
        compare(Logic.prune(list, now).length, 1);
        compare(Logic.deserialize(Logic.serialize(list), now), [{ id: 0, appName: "a", summary: "s", body: "b", urgency: "low", kind: "info", time: now - day, read: true, closed: "closed" }]);
        compare(Logic.deserialize("", now), []);
        compare(Logic.deserialize("{", now), null);
        compare(Logic.deserialize('{"version":9,"entries":[]}', now), null);
        compare(Logic.deserialize('{"version":1,"entries":[null,{"time":"x"}]}', now), []);
        let h = [];
        for (let i = 1; i <= 505; i++)
            h = Logic.record(h, { id: i, time: i }, Logic.HISTORY_SIZE);
        compare(h.length, 500);
    }

    function test_kind() {
        compare(Logic.kind("network.error", []), "error");
        compare(Logic.kind("email.bounced", []), "error");
        compare(Logic.kind("im.received", ["dialog-warning"]), "warning");
        compare(Logic.kind(undefined, ["", "image://icon/dialog-error"]), "error");
        compare(Logic.kind("", ["dialog-warning-symbolic", "/usr/share/x/network-error.svg"]), "error");
        compare(Logic.kind("", ["terror", "error-prone", null]), "info");
    }

    function test_rules() {
        const rules = [{ app: "Discord", urgency: "normal" }, null, "x"];
        compare(Logic.rule(rules, "discord"), rules[0]);
        compare(Logic.rule(rules, "other"), null);
        compare(Logic.classify("critical", "error", rules[0]), { urgency: "normal", kind: "error" });
        compare(Logic.classify("low", "info", { urgency: "bad", kind: "error" }), { urgency: "low", kind: "error" });
        compare(Logic.withRule([], "backup", "critical", ""), [{ app: "backup", urgency: "critical" }]);
        compare(Logic.withRule([{ app: "Backup" }, { app: "b" }], "backup", "", "error"), [{ app: "b" }, { app: "backup", kind: "error" }]);
        compare(Logic.withRule([{ app: "backup" }], "backup", "", ""), []);
        compare(Logic.withRule([], "", "low", ""), null);
        compare(Logic.withRule([], "a", "huge", ""), null);
        compare(Logic.expiryMs(-1, "normal", "error"), 10000);
        compare(Logic.expiryMs(-1, "normal", "warning"), 5000);
        compare(Logic.expiryMs(3000, "normal", "error"), 3000);
    }
}
