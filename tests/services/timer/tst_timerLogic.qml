import QtQuick
import QtTest
import "../../../services/timer/timerLogic.js" as Logic

TestCase {
    name: "TimerLogic"

    function test_clampSeconds() {
        compare(Logic.clampSeconds(300), 300);
        compare(Logic.clampSeconds(12.6), 13);
        compare(Logic.clampSeconds(-5), 0);
        compare(Logic.clampSeconds("abc"), 0);
        compare(Logic.clampSeconds(Infinity), 0);
        compare(Logic.clampSeconds(999999), Logic.MAX_SECONDS);
    }

    function test_secondsLeft() {
        compare(Logic.secondsLeft(10000, 0), 10);
        compare(Logic.secondsLeft(10000, 100), 10);
        compare(Logic.secondsLeft(10000, 9001), 1);
        compare(Logic.secondsLeft(10000, 10000), 0);
        compare(Logic.secondsLeft(10000, 20000), 0);
    }

    function test_elapsed() {
        compare(Logic.elapsed(500, 1000, true, 1600), 1100);
        compare(Logic.elapsed(500, 1000, false, 1600), 500);
        compare(Logic.elapsed(0, 2000, true, 1000), 0);
    }

    function test_format() {
        compare(Logic.format(0), "00:00");
        compare(Logic.format(65), "01:05");
        compare(Logic.format(59.9), "00:59");
        compare(Logic.format(3600), "1:00:00");
        compare(Logic.format(3 * 3600 + 7 * 60 + 9), "3:07:09");
        compare(Logic.format(-3), "00:00");
    }

    function test_split() {
        compare(Logic.split(125), { minutes: 2, seconds: 5 });
        compare(Logic.split(-1), { minutes: 0, seconds: 0 });
    }

    function test_commands() {
        compare(Logic.notifyCommand("T", "B").slice(-3), ["--", "T", "B"]);
        compare(Logic.notifyCommand("T", "B")[0], "notify-send");
        compare(Logic.soundCommand("/x.oga"), ["pw-play", "--", "/x.oga"]);
    }
}
