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
}
