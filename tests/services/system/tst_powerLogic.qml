import QtQuick
import QtTest
import "../../../services/system/powerLogic.js" as Logic

TestCase {
    name: "PowerLogic"

    function test_stateName() {
        compare(Logic.stateName(1), "charging");
        compare(Logic.stateName(2), "discharging");
        compare(Logic.stateName(4), "full");
        compare(Logic.stateName(99), "unknown");
    }

    function test_battery() {
        compare(Logic.battery([], null, false), null);
        compare(Logic.battery(null, null, false), null);
        const b = Logic.battery([{ percent: 41.6, state: "discharging", timeToEmpty: 3600, timeToFull: 50 }], null, true);
        compare(b.percent, 42);
        compare(b.charging, false);
        compare(b.onBattery, true);
        compare(b.timeToEmpty, 3600);
        compare(b.timeToFull, 0);
        const c = Logic.battery([{ percent: 80, state: "charging", timeToEmpty: 9, timeToFull: 600 }], null, false);
        compare(c.charging, true);
        compare(c.timeToEmpty, 0);
        compare(c.timeToFull, 600);
        // Two batteries: the combined display device.
        const two = Logic.battery([{ percent: 10, state: "discharging" }, { percent: 90, state: "discharging" }],
            { percent: 50, state: "discharging", timeToEmpty: 100 }, true);
        compare(two.percent, 50);
        compare(two.count, 2);
    }

    function test_alerts() {
        const at = (percent, onBattery, charging) => ({ percent: percent, onBattery: onBattery, charging: charging });
        compare(Logic.alertLevel(null, 15, 5), "none");
        compare(Logic.alertLevel(at(50, true, false), 15, 5), "none");
        compare(Logic.alertLevel(at(15, true, false), 15, 5), "low");
        compare(Logic.alertLevel(at(5, true, false), 15, 5), "critical");
        compare(Logic.alertLevel(at(5, false, false), 15, 5), "none");
        compare(Logic.alertLevel(at(5, true, true), 15, 5), "none");
        compare(Logic.alertLevel(at(14, true, false), "bad", -1), "low");
        compare(Logic.alertLevel(at(18, true, false), 10, 20), "none");
        compare(Logic.alertLevel(at(9, true, false), 10, 20), "critical");
        verify(Logic.shouldAlert("none", "low"));
        verify(Logic.shouldAlert("low", "critical"));
        verify(Logic.shouldAlert("none", "critical"));
        verify(!Logic.shouldAlert("critical", "low"));
        verify(!Logic.shouldAlert("low", "low"));
        verify(!Logic.shouldAlert("low", "none"));
    }

    function test_duration() {
        compare(Logic.duration(0), null);
        compare(Logic.duration(-5), null);
        compare(Logic.duration(30), { hours: 0, minutes: 1 });
        compare(Logic.duration(5400), { hours: 1, minutes: 30 });
    }

    function test_alertCommand() {
        const cmd = Logic.alertCommand("critical", "T", "B");
        compare(cmd[0], "notify-send");
        verify(cmd.includes("--urgency=critical"));
        compare(cmd.slice(-3), ["--", "T", "B"]);
        verify(Logic.alertCommand("low", "T", "B").includes("--urgency=normal"));
    }
}
