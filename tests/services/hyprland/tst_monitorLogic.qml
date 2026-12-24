import QtQuick
import QtTest
import "../../../services/hyprland/monitorLogic.js" as Logic

// Displays from Settings (P5-031).
TestCase {
    name: "MonitorLogic"

    function raw(over) {
        return Object.assign({
            name: "HDMI-A-1", description: "Maker MODEL 123", width: 3440, height: 1440, refreshRate: 59.999, x: 0, y: 0, scale: 1,
            transform: 0, focused: true, disabled: false, mirrorOf: "none",
            availableModes: ["3440x1440@60.00Hz", "3840x2160@29.97Hz", "3440x1440@50.00Hz", "1920x1080@60.00Hz", "1920x1080@59.94Hz", "nonsense"]
        }, over);
    }

    function monitor(over) {
        return Logic.parseMonitors(JSON.stringify([raw(over)]))[0];
    }

    function setting(over) {
        return Object.assign({ key: "desc:Maker MODEL 123", mode: "1920x1080@60.00", scale: 1, x: 0, y: 0, transform: 0 }, over);
    }

    function test_parseMonitors() {
        compare(Logic.parseMonitors("Couldn't connect"), null);
        compare(Logic.parseMonitors("{}"), null);
        const m = monitor();
        compare(m.key, "desc:Maker MODEL 123");
        compare(m.mode, "3440x1440@60.00");
        compare(m.modes.length, 5);
        compare(monitor({ description: "" }).key, "HDMI-A-1");
        // A nested window's size is not an offered mode.
        compare(monitor({ width: 1671, height: 1346 }).mode, "");
        compare(Logic.parseMonitors(JSON.stringify([raw({ name: 'x" })' })])).length, 0);
    }

    function test_sharedDescription() {
        const list = Logic.parseMonitors(JSON.stringify([raw(), raw({ name: "DP-1" })]));
        compare(list.map(m => m.key), ["HDMI-A-1", "DP-1"]);
    }

    function test_resolutions() {
        const r = Logic.resolutions(monitor().modes);
        compare(r.map(o => o.size), ["3840x2160", "3440x1440", "1920x1080"]);
        compare(r[1].rates.map(o => o.refresh), [60, 50]);
        compare(r[2].rates[0].mode, "1920x1080@60.00");
    }

    function test_modeForSize() {
        const modes = monitor().modes;
        compare(Logic.modeForSize(modes, "1920x1080", 60), "1920x1080@60.00");
        compare(Logic.modeForSize(modes, "1920x1080", 50), "1920x1080@59.94");
        compare(Logic.modeForSize(modes, "800x600", 60), "");
        compare(Logic.modeLabel("3440x1440@59.94"), "3440 × 1440, 59.94 Hz");
    }

    function test_scales() {
        const s = Logic.scalesFor("3440x1440@60.00");
        verify(s.includes(1) && s.includes(1.25) && s.includes(2));
        verify(!s.includes(1.5));
        verify(s.every(v => Number.isInteger(Math.round(3440 / v * 1e6) / 1e6) && Number.isInteger(Math.round(1440 / v * 1e6) / 1e6)));
        verify(Logic.scalesFor("1920x1080@60").includes(1.5));
        compare(Logic.scalesFor("640x480@59.94").filter(v => v > 1), []);
        verify(Logic.scalesFor("320x200@60").includes(1));
        compare(Logic.scalesFor("bad"), []);
        verify(Math.abs(Logic.nearestScale("3440x1440@60", 1.5) - 1.6) < 0.001);
    }

    function test_changed() {
        const m = monitor({ scale: 1.25 });
        compare(Logic.changed(m, { mode: "1920x1080@59.94" }).setting, setting({ mode: "1920x1080@59.94", scale: 1.25 }));
        compare(Logic.changed(m, { mode: "99999x1@60" }).error, "mode");
        compare(Logic.changed(m, { mode: "2560x1440@60.00" }).error, "mode");
        compare(Logic.changed(m, { scale: 1.5 }).error, "value");
        compare(Logic.changed(m, { transform: 8 }).error, "value");
        compare(Logic.changed(m, { x: 1.5 }).error, "value");
        compare(Logic.changed(m, { x: "0" }).error, "value");
        compare(Logic.changed(monitor({ disabled: true }), {}).error, "disabled");
        compare(Logic.changed(monitor({ mirrorOf: "0" }), {}).error, "mirrored");
        compare(Logic.changed(undefined, {}).error, "disabled");
    }

    function test_settingsFrom() {
        const r = Logic.settingsFrom([setting(), setting({ mode: "x" }), setting({ x: 10 }), null]);
        compare(r.dropped, 2);
        compare(r.settings, [setting({ x: 10 })]);
        compare(Logic.settingsFrom(undefined).settings, []);
        compare(Logic.withSetting([setting()], setting({ y: 5 })), [setting({ y: 5 })]);
    }

    function test_pending() {
        const m = monitor();
        compare(Logic.pending([m], [setting()]).length, 1);
        compare(Logic.pending([m], [Logic.settingOf(m)]), []);
        compare(Logic.pending([m], [setting({ key: "DP-9" })]), []);
        compare(Logic.pending([m], [setting({ mode: "2560x1440@60.00" })]), []);
        compare(Logic.pending([monitor({ disabled: true })], [setting()]), []);
    }

    function test_lua() {
        compare(Logic.lua([setting({ key: 'desc:A "B" \\', scale: 4 / 3, x: -10 })]),
            '(function() hl.monitor({ output = "desc:A \\"B\\" \\\\", mode = "1920x1080@60.00", position = "-10x0", scale = 1.333333, transform = 0 }) end)()');
        compare(Logic.lua([]), "");
        compare(Logic.lua([setting({ mode: '1x1" })' })]), "");
        compare(Logic.lua([setting({ x: '0" })' })]), "");
        compare(Logic.lua([setting({ key: "a\nb" })]), "");
    }

    function test_originals() {
        const m = monitor();
        const first = Logic.withOriginals([], [m]);
        compare(first, [Logic.settingOf(m)]);
        compare(Logic.withOriginals(first, [monitor({ width: 1920, height: 1080 })]), first);
        compare(Logic.parseOriginals(JSON.stringify(first.concat([{ key: "x" }]))), first);
        compare(Logic.parseOriginals("garbage"), []);
    }
}
