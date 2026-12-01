import QtQuick
import QtTest
import "../../../services/updates/updatesLogic.js" as Logic

TestCase {
    name: "UpdatesLogic"

    function test_parseUpdates() {
        const text = [
            "alsa-card-profiles 1:1.6.11-2 -> 1:1.6.12-1",
            ":: Searching AUR for updates...",
            "brave-bin 1:1.100.58-1 -> 1:1.100.59-1 [7d4h]",
            "python-imageio-ffmpeg 0.8.1-1 -> 0.8.2-1 [1d14h]",
            "Some-AUR_pkg+x@1 1-1 -> 2-1 [45m]",
            "bad name 1 -> 2",
            "$(rm) 1-1 -> 2-1",
            "pkg 1-1 2-1",
            ""
        ].join("\n");
        compare(Logic.parseUpdates(text), [
            { name: "alsa-card-profiles", from: "1:1.6.11-2", to: "1:1.6.12-1", ageHours: null },
            { name: "brave-bin", from: "1:1.100.58-1", to: "1:1.100.59-1", ageHours: 172 },
            { name: "python-imageio-ffmpeg", from: "0.8.1-1", to: "0.8.2-1", ageHours: 38 },
            { name: "Some-AUR_pkg+x@1", from: "1-1", to: "2-1", ageHours: 0 }
        ]);
        compare(Logic.parseUpdates(""), []);
        compare(Logic.parseUpdates(undefined), []);
    }

    function test_parseAge() {
        compare(Logic.parseAge("3d22h"), 94);
        compare(Logic.parseAge("2h"), 2);
        compare(Logic.parseAge("90m"), 1);
        compare(Logic.parseAge("1d"), 24);
        compare(Logic.parseAge(""), null);
        compare(Logic.parseAge("soon"), null);
        compare(Logic.parseAge(undefined), null);
    }

    function test_sourceResult() {
        compare(Logic.sourceResult("official", { outcome: "ok", exitCode: 0, stdout: "a 1 -> 2\n", stderr: "" }), { ok: true, packages: [{ name: "a", from: "1", to: "2", ageHours: null }] });
        compare(Logic.sourceResult("official", { outcome: "failed", exitCode: 2, stdout: "", stderr: "" }), { ok: true, packages: [] });
        compare(Logic.sourceResult("official", { outcome: "failed", exitCode: 1, stdout: "", stderr: "Cannot fetch updates" }), { ok: false, reason: "exit 1" });
        compare(Logic.sourceResult("aur", { outcome: "failed", exitCode: 1, stdout: "", stderr: "" }), { ok: true, packages: [] });
        compare(Logic.sourceResult("aur", { outcome: "failed", exitCode: 1, stdout: "", stderr: "error: network" }), { ok: false, reason: "exit 1" });
        compare(Logic.sourceResult("aur", { outcome: "failed", exitCode: 2, stdout: "", stderr: "" }), { ok: false, reason: "exit 2" });
        compare(Logic.sourceResult("official", { outcome: "timeout", exitCode: -1, stdout: "", stderr: "" }), { ok: false, reason: "timed out" });
    }

    function test_total() {
        compare(Logic.total([{ name: "a" }, { name: "b" }], [{ name: "b" }, { name: "c" }]), 3);
        compare(Logic.total([], []), 0);
        compare(Logic.total(undefined, null), 0);
    }

    function test_nextDue() {
        const h = 3600000, m = 60000;
        compare(Logic.nextDue(0, 0), 0);
        compare(Logic.nextDue(1000, 0), 1000 + 3 * h);
        compare(Logic.nextDue(1000, 1), 1000 + 15 * m);
        compare(Logic.nextDue(1000, 2), 1000 + 30 * m);
        compare(Logic.nextDue(1000, 4), 1000 + 120 * m);
        compare(Logic.nextDue(1000, 5), 1000 + 3 * h);
        compare(Logic.nextDue(1000, 50), 1000 + 3 * h);
    }

    function test_cache() {
        const state = {
            lastCheck: 123,
            failures: 1,
            official: { status: "failed", packages: [{ name: "a", from: "1", to: "2", ageHours: null }], checkedAt: 100 },
            aur: { status: "ok", packages: [], checkedAt: 123 }
        };
        compare(Logic.parseCache(Logic.serializeCache(state)), state);
        compare(Logic.parseCache("not json"), null);
        compare(Logic.parseCache('{"version":2,"lastCheck":1}'), null);
        const odd = Logic.parseCache('{"version":1,"lastCheck":5,"failures":-3,"official":{"status":"weird","checkedAt":1,"packages":[{"name":"bad name","from":"1","to":"2"},{"name":"ok","from":"1","to":"2","ageHours":"x"}]}}');
        compare(odd, { lastCheck: 5, failures: 0, official: { status: "unknown", packages: [{ name: "ok", from: "1", to: "2", ageHours: null }], checkedAt: 1 }, aur: { status: "unknown", packages: [], checkedAt: null } });
    }
}
