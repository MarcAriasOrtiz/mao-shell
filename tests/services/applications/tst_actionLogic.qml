import QtQuick
import QtTest
import "../../../services/applications/actionLogic.js" as Logic

TestCase {
    name: "ActionLogic"

    function action(extra) {
        return Object.assign({ name: "Gaming", keyword: "gaming", steps: [{ type: "app", id: "steam.desktop" }] }, extra ?? {});
    }

    function test_normalizeDefaults() {
        const r = Logic.normalize([action()]);
        compare(r.errors, []);
        compare(r.actions.length, 1);
        const a = r.actions[0];
        compare(a.name, "Gaming");
        compare(a.description, "");
        compare(a.icon, "sparkles");
        compare(a.confirm, true);
        compare(a.shortcut, false);
        compare(a.steps, [{ type: "app", id: "steam.desktop" }]);
    }

    function test_normalizeFields() {
        const a = Logic.normalize([action({ name: "  Juego  ", icon: "gamepad", confirm: false, shortcut: true, description: "x".repeat(300) })]).actions[0];
        compare(a.name, "Juego");
        compare(a.icon, "gamepad");
        compare(a.confirm, false);
        compare(a.shortcut, true);
        compare(a.description.length, 160);
        compare(Logic.normalize([action({ icon: "no-such-icon" })]).actions[0].icon, "sparkles");
    }

    function test_normalizeDrops() {
        compare(Logic.normalize(null).actions, []);
        compare(Logic.normalize(undefined).errors, []);
        compare(Logic.normalize("x").errors.length, 1);
        const r = Logic.normalize([
            action({ name: "" }),
            action({ keyword: "Bad Word" }),
            action({ keyword: "-x" }),
            action(),
            action({ name: "Again" }),
            action({ keyword: "empty", steps: [] }),
            action({ keyword: "broken", steps: [{ type: "shell", line: "rm -rf /" }] }),
            null
        ]);
        compare(r.actions.map(a => a.keyword), ["gaming"]);
        compare(r.errors.length, 7);
    }

    function test_steps() {
        const steps = [
            { type: "app", id: "firefox.desktop" },
            { type: "app", id: "a/b" },
            { type: "action", id: "dnd:on" },
            { type: "action", id: "profile:glass" },
            { type: "action", id: "palette:intense" },
            { type: "action", id: "sink:alsa_output.pci-0000_00_1f.3.analog-stereo" },
            { type: "action", id: "bt-connect:AA:BB:CC:DD:EE:FF" },
            { type: "action", id: "bt-connect:aa:bb" },
            { type: "action", id: "rm:everything" },
            { type: "command", command: ["steam", "-silent"] },
            { type: "command", command: "steam -silent" },
            { type: "command", command: ["../bin/x"] },
            { type: "command", command: [] },
            { type: "open", target: "https://example.org/a?b=1" },
            { type: "open", target: "~/Descargas" },
            { type: "open", target: "/etc/../root" },
            { type: "open", target: "relative/path" },
            { type: "open", target: "-x" },
            { type: "open", target: "javascript:alert(1)" }
        ];
        const r = Logic.normalize([action({ steps: steps })]);
        compare(r.actions[0].steps.map(s => s.type), ["app", "action", "action", "action", "action", "action", "command", "open", "open"]);
        compare(r.errors.length, 10);
        compare(r.actions[0].steps[6], { type: "command", command: ["steam", "-silent"] });
    }

    function test_maxSteps() {
        const steps = [];
        for (let i = 0; i < 20; i++)
            steps.push({ type: "action", id: "dnd:on" });
        const r = Logic.normalize([action({ steps: steps })]);
        compare(r.actions[0].steps.length, 12);
        compare(r.errors.length, 1);
    }

    function test_validAction() {
        verify(Logic.validAction("lock"));
        verify(Logic.validAction("open:settings"));
        verify(Logic.validAction("palette:normal"));
        verify(!Logic.validAction("palette:nope"));
        verify(!Logic.validAction("open:anything"));
        verify(!Logic.validAction(""));
        verify(!Logic.validAction(null));
        compare(Logic.parseAction("sink:a:b"), { kind: "sink", target: "a:b" });
    }

    function test_targets() {
        compare(Logic.expandTarget("~", "/home/u"), "/home/u");
        compare(Logic.expandTarget("~/Música", "/home/u"), "/home/u/Música");
        compare(Logic.expandTarget("/tmp", "/home/u"), "/tmp");
        verify(!Logic.validTarget("https://a b"));
        verify(!Logic.validTarget("file:///etc"));
    }

    function test_search() {
        const list = Logic.normalize([
            action({ name: "Modo juego", keyword: "gaming", description: "Steam y No molestar" }),
            action({ name: "Trabajo", keyword: "work" }),
            action({ name: "Gaming retro", keyword: "g" })
        ]).actions;
        compare(Logic.search(list, "g").map(a => a.keyword), ["g"]);
        compare(Logic.search(list, "gaming").map(a => a.keyword), ["gaming", "g"]);
        compare(Logic.search(list, "molestar").map(a => a.keyword), ["gaming"]);
        compare(Logic.search(list, "modo").map(a => a.keyword), ["gaming"]);
        compare(Logic.search(list, "").length, 0);
        compare(Logic.search(list, "w").length, 0);
    }

    function test_commandLine() {
        compare(Logic.commandLine(["steam", "-silent"]), "steam -silent");
        compare(Logic.commandLine(["notify-send", "hola mundo"]), "notify-send 'hola mundo'");
        compare(Logic.commandLine(["echo", "it's"]), "echo \"it's\"");
        compare(Logic.parseCommand("notify-send 'hola mundo'").command, ["notify-send", "hola mundo"]);
        compare(Logic.parseCommand(Logic.commandLine(["echo", "it's"])).command, ["echo", "it's"]);
        compare(Logic.parseCommand("").error, "empty");
        compare(Logic.parseCommand("'open").error, "quote");
        compare(Logic.parseCommand("../x").error, "invalid");
    }

    function test_keywordFor() {
        compare(Logic.keywordFor("Modo juego", []), "modo-juego");
        compare(Logic.keywordFor("Modo juego", ["modo-juego"]), "modo-juego-2");
        compare(Logic.keywordFor("¡¡", []), "action");
        compare(Logic.shortcutName("gaming"), "action-gaming");
    }

    function test_check() {
        compare(Logic.check([action({ steps: [] })]).error, "");
        compare(Logic.check([action({ name: " " })]).error, "settings.error.actionName");
        compare(Logic.check([action({ keyword: "A" })]).error, "settings.error.actionKeyword");
        compare(Logic.check([action(), action()]).error, "settings.error.actionKeywordTaken");
        compare(Logic.check([action({ steps: [{ type: "open", target: "x" }] })]).error, "settings.error.actionStep");
        compare(Logic.check("x").error, "settings.error.type");
        const v = Logic.check([action({ name: " A ", confirm: false })]).value[0];
        compare(v.name, "A");
        compare(v.confirm, false);
        compare(v.icon, "sparkles");
    }

    function test_label() {
        compare(Logic.label("dnd:on").key, "launcher.action.dndOn");
        compare(Logic.label("lock").key, "launcher.action.lock");
        compare(Logic.label("profile:glass").paramKeys.name, "settings.option.appearance.profile.glass");
        compare(Logic.label("palette:soft").key, "launcher.action.palette");
        compare(Logic.label("sink:x").params.device, "x");
        compare(Logic.label("nope").key, "");
        verify(Logic.ACTIONS.every(id => Logic.label(id).key !== ""));
    }
}
