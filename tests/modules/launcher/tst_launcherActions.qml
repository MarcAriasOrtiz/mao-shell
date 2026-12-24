import QtQuick
import QtTest
import "../../../modules/launcher/launcherActions.js" as Actions

TestCase {
    name: "LauncherActions"

    readonly property var sample: ({
        session: [{ name: "suspend", available: true }, { name: "logout", available: true }, { name: "reboot", available: false }, { name: "shutdown", available: true }, { name: "evil", available: true }],
        dnd: { available: true, active: false },
        bluetooth: { available: true, enabled: true, devices: [
            { address: "AA:BB", name: "Ear (2)", connected: true, paired: true },
            { address: "CC:DD", name: "Mouse", connected: false, paired: true },
            { address: "EE:FF", name: "Nearby", connected: false, paired: false }
        ] },
        wifi: { present: false, enabled: false },
        sinks: [{ name: "alsa.hdmi", description: "HDMI", isDefault: true }, { name: "bluez.ear", description: "Ear (2)", isDefault: false }],
        sources: []
    })

    function ids(list) {
        return list.map(a => a.id);
    }

    function test_actions() {
        compare(ids(Actions.actions(sample)), [
            "session:suspend", "session:logout", "session:shutdown", "dnd:on", "bluetooth:off",
            "bt-disconnect:AA:BB", "bt-connect:CC:DD", "sink:bluez.ear",
            "open:dashboard", "open:control", "open:power-menu", "open:wallpapers", "open:settings"
        ]);
        compare(Actions.actions(sample)[5].params, { device: "Ear (2)" });
    }

    function test_states() {
        const s = JSON.parse(JSON.stringify(sample));
        s.dnd.active = true;
        s.bluetooth.enabled = false;
        s.wifi = { present: true, enabled: true };
        const list = ids(Actions.actions(s));
        verify(list.includes("dnd:off"));
        verify(list.includes("bluetooth:on"));
        verify(!list.some(id => id.startsWith("bt-")));
        verify(list.includes("wifi:off"));
        compare(ids(Actions.actions({})), ["open:dashboard", "open:control", "open:power-menu", "open:wallpapers", "open:settings"]);
        compare(ids(Actions.actions(null)).length, 5);
    }

    function test_clipboard() {
        const s = JSON.parse(JSON.stringify(sample));
        s.clipboard = { available: true, recorder: "mao-shell" };
        let list = ids(Actions.actions(s));
        verify(list.includes("clipboard:open") && list.includes("clipboard:pause") && list.includes("clipboard:clear"));
        s.clipboard.recorder = "paused";
        verify(ids(Actions.actions(s)).includes("clipboard:resume"));
        // Recording by the user's own watchers cannot be paused from here.
        s.clipboard.recorder = "external";
        list = ids(Actions.actions(s));
        verify(!list.includes("clipboard:pause") && !list.includes("clipboard:resume") && list.includes("clipboard:clear"));
        s.clipboard.available = false;
        verify(!ids(Actions.actions(s)).some(id => id.startsWith("clipboard:")));
    }

    // Activity profiles (P5-018): the ones not on, and "none" while one is.
    function test_activity() {
        const s = JSON.parse(JSON.stringify(sample));
        s.activity = { profiles: [{ name: "Juego", icon: "gamepad" }, { name: "Trabajo", icon: "nope" }, { name: "" }, null], active: "" };
        let list = Actions.actions(s).filter(a => a.id.startsWith("activity:"));
        compare(list.map(a => a.id), ["activity:Juego", "activity:Trabajo"]);
        compare(list[0].params, { name: "Juego" });
        compare(list[0].icon, "gamepad");
        s.activity.active = "Juego";
        list = Actions.actions(s).filter(a => a.id.startsWith("activity:"));
        compare(list.map(a => a.id), ["activity:Trabajo", "activity:"]);
        compare(list[1].key, "activityNone");
        compare(Actions.parse("activity:"), { kind: "activity", target: "" });
    }

    function test_parse() {
        compare(Actions.parse("session:reboot"), { kind: "session", target: "reboot" });
        compare(Actions.parse("bt-connect:AA:BB:CC"), { kind: "bt-connect", target: "AA:BB:CC" });
        compare(Actions.parse("x"), { kind: "x", target: "" });
    }

    function test_search() {
        const entries = [
            { id: "session:shutdown", name: "Apagar", keywords: "apagar shutdown poweroff" },
            { id: "session:reboot", name: "Reiniciar", keywords: "reboot restart" },
            { id: "dnd:on", name: "Activar No molestar", keywords: "notificaciones silencio" },
            { id: "open:control", name: "Centro de control", keywords: "control center" }
        ];
        compare(Actions.search(entries, "apag", 4).map(e => e.id), ["session:shutdown"]);
        compare(Actions.search(entries, "REBOOT", 4).map(e => e.id), ["session:reboot"]);
        compare(Actions.search(entries, "molestar", 4).map(e => e.id), ["dnd:on"]);
        compare(Actions.search(entries, "centro", 4).map(e => e.id), ["open:control"]);
        compare(Actions.search(entries, "a", 4), []);
        compare(Actions.search(entries, "zzz", 4), []);
    }
}
