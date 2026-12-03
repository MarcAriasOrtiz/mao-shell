import QtQuick
import QtTest
import "../../../services/notifications/dndLogic.js" as Logic

TestCase {
    name: "DndLogic"

    function at(day, hour, minute) {
        return new Date(2026, 11, day, hour, minute).getTime();
    }

    readonly property var night: ({ scheduled: true, from: "23:00", to: "08:00", skipUntil: 0 })

    function test_schedule() {
        compare(Logic.scheduleEnd(night, at(3, 22, 59)), 0);
        compare(Logic.scheduleEnd(night, at(3, 23, 0)), at(4, 8, 0));
        compare(Logic.scheduleEnd(night, at(4, 7, 59)), at(4, 8, 0));
        compare(Logic.scheduleEnd(night, at(4, 8, 0)), 0);
        const day = { scheduled: true, from: "09:00", to: "17:30" };
        compare(Logic.scheduleEnd(day, at(3, 12, 0)), at(3, 17, 30));
        compare(Logic.scheduleEnd(day, at(3, 18, 0)), 0);
        compare(Logic.scheduleEnd({ scheduled: true, from: "25:00", to: "08:00" }, at(3, 1, 0)), 0);
        compare(Logic.scheduleEnd({ scheduled: true, from: "08:00", to: "08:00" }, at(3, 8, 0)), 0);
        compare(Logic.scheduleEnd({ scheduled: false, from: "23:00", to: "08:00" }, at(3, 1, 0)), 0);
    }

    function test_reason() {
        const now = at(3, 23, 30);
        compare(Logic.reason({}, now), "");
        compare(Logic.reason(undefined, now), "");
        compare(Logic.reason({ enabled: true, until: now + 1 }, now), "manual");
        compare(Logic.reason({ until: now + 1 }, now), "temporary");
        compare(Logic.reason({ until: now }, now), "");
        compare(Logic.reason(night, now), "schedule");
        compare(Logic.reason(Object.assign({}, night, { skipUntil: at(4, 8, 0) }), now), "");
        compare(Logic.reason(Object.assign({}, night, { skipUntil: at(4, 8, 0) }), at(4, 23, 30)), "schedule");
        compare(Logic.endsAt(night, now), at(4, 8, 0));
        compare(Logic.endsAt({ enabled: true }, now), 0);
    }

    function test_tomorrow() {
        compare(Logic.tomorrow(at(3, 23, 30)), at(4, 8, 0));
        compare(Logic.tomorrow(at(4, 2, 0)), at(4, 8, 0));
    }

    function test_silences() {
        const s = { allowCritical: true, exceptions: ["boss"] };
        verify(!Logic.silences(s, false, "normal", "chat"));
        verify(Logic.silences(s, true, "normal", "chat"));
        verify(!Logic.silences(s, true, "critical", "chat"));
        verify(Logic.silences({ allowCritical: false }, true, "critical", "chat"));
        verify(!Logic.silences(s, true, "low", "boss"));
        compare(Logic.toggled(["a"], "b"), ["a", "b"]);
        compare(Logic.toggled(["a", "b"], "a"), ["b"]);
        compare(Logic.toggled(null, "a"), ["a"]);
    }
}
