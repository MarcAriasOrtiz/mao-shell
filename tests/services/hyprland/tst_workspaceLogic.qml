import QtQuick
import QtTest
import "../../../services/hyprland/workspaceLogic.js" as Logic

TestCase {
    name: "WorkspaceLogic"

    function ws(id, monitor, extra) {
        return Object.assign({ id: id, name: String(id), monitor: monitor, active: false, focused: false, urgent: false, windows: 0 }, extra || {});
    }

    function keys(list) {
        return list.map(e => e.key);
    }

    function test_singleMonitorFillsEmptySlots() {
        const all = [ws(3, "A", { windows: 1 }), ws(1, "A", { active: true, focused: true, windows: 2 })];
        const model = Logic.forMonitor(all, "A", "", 5);
        compare(keys(model), ["id:1", "id:2", "id:3", "id:4", "id:5"]);
        compare(model[0].active, true);
        compare(model[0].occupied, true);
        compare(model[1].exists, false);
        compare(model[1].occupied, false);
        compare(model[2].occupied, true);
        compare(model[2].active, false);
    }

    function test_slotsExtendToHighestId() {
        const model = Logic.forMonitor([ws(8, "A", { active: true })], "A", "", 5);
        compare(keys(model), ["id:1", "id:2", "id:3", "id:4", "id:5", "id:6", "id:7", "id:8"]);
        compare(Logic.forMonitor([ws(8, "A")], "A", "", 0).length, 8);
        compare(keys(Logic.forMonitor([ws(2, "A")], "A", "", 0)), ["id:1", "id:2"]);
        compare(Logic.forMonitor([], "A", "", 0), []);
    }

    function test_otherMonitorsWorkspacesAreNotShown() {
        const all = [ws(1, "A", { active: true }), ws(2, "A"), ws(4, "B", { active: true })];
        compare(keys(Logic.forMonitor(all, "A", "", 5)), ["id:1", "id:2", "id:3", "id:5"]);
        compare(keys(Logic.forMonitor(all, "B", "", 5)), ["id:3", "id:4", "id:5"]);
        compare(Logic.forMonitor(all, "B", "", 5)[1].active, true);
        compare(keys(Logic.forMonitor(all, "C", "", 0)), []);
    }

    function test_specialWorkspaces() {
        const all = [
            ws(1, "A", { active: true }),
            { id: -98, name: "special:magic", monitor: "A", windows: 1 },
            { id: -97, name: "special:term", monitor: "A", windows: 0 },
            { id: -96, name: "special:other", monitor: "B", windows: 1 }
        ];
        const model = Logic.forMonitor(all, "A", "special:magic", 2);
        compare(keys(model), ["id:1", "id:2", "special:magic", "special:term"]);
        compare(model[2].special, true);
        compare(model[2].label, "magic");
        compare(model[2].active, true);
        compare(model[2].occupied, true);
        compare(model[3].active, false);
        // A special workspace never hides a numbered slot.
        verify(!model.some(e => e.key === "id:-98"));
    }

    function test_namedAndOutOfRangeWorkspaces() {
        const model = Logic.forMonitor([ws(1, "A", { name: "web" }), ws(150, "A")], "A", "", 2);
        compare(model[0].label, "web");
        compare(keys(model), ["id:1", "id:2", "id:150"]);
    }

    function test_invalidInput() {
        compare(Logic.forMonitor(null, "A", "", 3).length, 3);
        compare(Logic.forMonitor([null, 3, ws(1, "A")], "A", "", 1).length, 1);
        compare(Logic.forMonitor([ws(1, "A")], "A", "", NaN).length, 1);
    }

    function test_parseActiveSpecial() {
        compare(Logic.parseActiveSpecial("special:magic,HDMI-A-1"), { monitor: "HDMI-A-1", name: "special:magic" });
        compare(Logic.parseActiveSpecial(",HDMI-A-1"), { monitor: "HDMI-A-1", name: "" });
        compare(Logic.parseActiveSpecial("special:a,b,DP-1"), { monitor: "DP-1", name: "special:a,b" });
        compare(Logic.parseActiveSpecial("2,DP-1"), null);
        compare(Logic.parseActiveSpecial("special:magic,"), null);
        compare(Logic.parseActiveSpecial("nocomma"), null);
        compare(Logic.parseActiveSpecial(undefined), null);
    }

    function test_focusDispatchLua() {
        compare(Logic.focusDispatch({ id: 3, special: false }, true), "hl.dsp.focus({ workspace = 3 })");
        compare(Logic.focusDispatch({ name: "special:magic", special: true }, true), "hl.dsp.workspace.toggle_special(\"magic\")");
        compare(Logic.focusDispatch({ id: 3, special: false }, false), "workspace 3");
        compare(Logic.focusDispatch({ name: "special:magic", special: true }, false), "togglespecialworkspace magic");
    }

    function test_focusDispatchRejectsUnsafeTargets() {
        compare(Logic.focusDispatch(null, true), "");
        compare(Logic.focusDispatch({ id: 0, special: false }, true), "");
        compare(Logic.focusDispatch({ id: 101, special: false }, true), "");
        compare(Logic.focusDispatch({ id: 1.5, special: false }, true), "");
        compare(Logic.focusDispatch({ id: "1); os.exit(", special: false }, true), "");
        compare(Logic.focusDispatch({ name: "special:x\"); os.exit(", special: true }, true), "");
        compare(Logic.focusDispatch({ name: "magic", special: true }, true), "");
        compare(Logic.focusDispatch({ name: "special:", special: true }, true), "");
        compare(Logic.focusDispatch({ name: "special:a b", special: true }, false), "");
    }

    function test_neighbour() {
        const e = (id, active) => ({ key: `id:${id}`, id: id, special: false, active: active });
        const list = [e(1, false), e(2, true), e(3, false), { key: "special:music", special: true, active: false }];
        compare(Logic.neighbour(list, 1).id, 3);
        compare(Logic.neighbour(list, -1).id, 1);
        // Stops at the ends; special workspaces are not part of it.
        compare(Logic.neighbour(list, 5).id, 3);
        compare(Logic.neighbour([e(1, false), e(2, true)], 1), null);
        compare(Logic.neighbour([e(1, true), e(2, false)], -1), null);
        compare(Logic.neighbour(list, 0), null);
        compare(Logic.neighbour([e(1, false), e(2, false)], 1), null);
        compare(Logic.neighbour(undefined, 1), null);
    }

    function test_focusWindowDispatch() {
        compare(Logic.focusWindowDispatch("0x55fab1808d50", true), 'hl.dsp.focus({ window = "address:0x55fab1808d50" })');
        compare(Logic.focusWindowDispatch("55fab1808d50", false), "focuswindow address:0x55fab1808d50");
        compare(Logic.focusWindowDispatch("0x55; exit", true), "");
        compare(Logic.focusWindowDispatch("", false), "");
        compare(Logic.focusWindowDispatch(null, true), "");
    }

    function test_appsByWorkspace() {
        const apps = Logic.appsByWorkspace([
            { workspace: 1, address: "0xa", appId: "kitty", activated: false },
            { workspace: 2, address: "0xb", appId: "firefox", activated: true },
            { workspace: 1, address: "0xc", appId: "code", activated: false },
            { workspace: 1, address: "0xd", appId: "kitty", activated: true },
            { workspace: undefined, address: "0xe", appId: "lost" },
            { workspace: 3, address: "", appId: "nowhere" },
            null
        ]);
        compare(Object.keys(apps).sort(), ["1", "2"]);
        compare(apps[1].map(a => a.appId), ["kitty", "code"]);
        compare(apps[1][0].addresses, ["0xa", "0xd"]);
        compare(apps[1][0].active, true);
        compare(apps[1][0].focused, 1);
        compare(apps[1][1].focused, -1);
        compare(apps[1][1].active, false);
        compare(apps[2][0].addresses, ["0xb"]);
        compare(Logic.appsByWorkspace(undefined), {});
    }

    function test_nextAddress() {
        compare(Logic.nextAddress({ addresses: ["0xa", "0xd"], focused: -1 }), "0xa");
        compare(Logic.nextAddress({ addresses: ["0xa", "0xd"], focused: 0 }), "0xd");
        compare(Logic.nextAddress({ addresses: ["0xa", "0xd"], focused: 1 }), "0xa");
        compare(Logic.nextAddress({ addresses: ["0xa"], focused: 0 }), "0xa");
        compare(Logic.nextAddress({ addresses: [] }), "");
        compare(Logic.nextAddress(null), "");
    }
}
