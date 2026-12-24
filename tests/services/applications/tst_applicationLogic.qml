import QtQuick
import QtTest
import "../../../services/applications/applicationLogic.js" as Logic

TestCase {
    name: "ApplicationLogic"

    function app(id, name, extra) {
        return Logic.snapshot(Object.assign({ id: id, name: name, comment: "", genericName: "", keywords: [], icon: "", runInTerminal: false }, extra ?? {}));
    }

    function ids(list) {
        return list.map(a => a.id);
    }

    function test_snapshot() {
        compare(app("a", "A", { comment: "c", genericName: "g" }).description, "c");
        compare(app("a", "A", { genericName: "g" }).description, "g");
        compare(app("a", "A", { runInTerminal: true }).terminal, true);
        compare(app("a", "A", { categories: ["Settings", "Qt"] }).settings, true);
        compare(app("a", "A").settings, false);
    }

    function test_settingsApps() {
        const apps = [app("z", "Zeta", { categories: ["Settings"] }), app("b", "Beta"), app("a", "Álfa", { categories: ["System", "Settings"] })];
        compare(ids(Logic.settingsApps(apps)), ["a", "z"]);
    }

    function test_usageOrder() {
        const apps = [app("z", "Zeta"), app("b", "Beta"), app("a", "Álfa"), app("c", "Ceta")];
        compare(ids(Logic.sortByUsage(apps, {})), ["a", "b", "c", "z"]);
        const usage = { z: { count: 2, last: 1 }, c: { count: 2, last: 5 }, b: { count: 9, last: 0 } };
        compare(ids(Logic.sortByUsage(apps, usage)), ["b", "c", "z", "a"]);
    }

    function test_search() {
        const apps = [
            app("files", "Archivos", { comment: "Explora carpetas" }),
            app("ff", "Firefox", { genericName: "Navegador web", keywords: ["internet"] }),
            app("vs", "Visual Studio Code"),
            app("cam", "Cámara"),
            app("enc", "Encoder")
        ];
        compare(ids(Logic.search(apps, "  ")), ids(apps));
        compare(ids(Logic.search(apps, "fire")), ["ff"]);
        compare(ids(Logic.search(apps, "CAMARA")), ["cam"]);
        compare(ids(Logic.search(apps, "cámara")), ["cam"]);
        compare(ids(Logic.search(apps, "internet")), ["ff"]);
        compare(ids(Logic.search(apps, "carpetas")), ["files"]);
        compare(ids(Logic.search(apps, "cod")), ["vs", "enc"]);
        compare(ids(Logic.search(apps, "code visual")), ["vs"]);
        compare(Logic.search(apps, "nothing at all"), []);
        compare(Logic.search(apps, ".*[("), []);
        compare(Logic.search(apps, "__proto__"), []);
    }

    function test_usageFile() {
        compare(Logic.parseUsage("no").ok, false);
        compare(Logic.parseUsage("null").ok, false);
        compare(Logic.parseUsage("{\"version\":2,\"apps\":{}}").ok, false);
        compare(Logic.parseUsage("{\"version\":1,\"apps\":[]}").ok, false);
        const parsed = Logic.parseUsage("{\"version\":1,\"apps\":{\"a\":{\"count\":3,\"last\":7},\"b\":{\"count\":-1,\"last\":7},\"c\":null,\"../d\":{\"count\":1,\"last\":1},\"__proto__\":{\"count\":1,\"last\":1}}}");
        compare(parsed.usage, { a: { count: 3, last: 7 } });
        compare(Logic.parseUsage(Logic.serializeUsage(parsed.usage)).usage, parsed.usage);
    }

    function test_recordUse() {
        let usage = Logic.recordUse({}, "a", 5);
        usage = Logic.recordUse(usage, "a", 6);
        compare(usage, { a: { count: 2, last: 6 } });
        compare(Logic.recordUse({}, "constructor", 1).constructor.count, 1);
        for (let i = 0; i < Logic.MAX_USAGE_ENTRIES + 5; i++)
            usage = Logic.recordUse(usage, `x${i}`, 100 + i);
        compare(Object.keys(usage).length, Logic.MAX_USAGE_ENTRIES);
        verify(usage.a === undefined);
    }

    function test_terminal() {
        compare(Logic.terminalCandidates("kitty", ""), ["kitty"]);
        compare(Logic.terminalCandidates("kitty -e rm", "foot"), []);
        compare(Logic.terminalCandidates("../x", ""), []);
        compare(Logic.terminalCandidates("/opt/../x", ""), []);
        compare(Logic.terminalCandidates(5, ""), []);
        compare(Logic.terminalCandidates("auto", "foot")[0], "foot");
        compare(Logic.terminalCandidates("auto", "a b")[0], Logic.TERMINALS[0]);
        // The reference terminal first, also where the session's PATH does not look.
        compare(Logic.terminalCandidates("auto", "", "/home/x").slice(0, 3), ["mao-term", "/home/x/.local/bin/mao-term", "xdg-terminal-exec"]);
        compare(Logic.terminalCandidates("auto", "").slice(0, 2), ["mao-term", "xdg-terminal-exec"]);
        compare(Logic.terminalCommand("/home/x/.local/bin/mao-term", ["nvim"]), ["/home/x/.local/bin/mao-term", "-e", "nvim"]);
        compare(Logic.terminalCommand("kitty", ["nvim"]), ["kitty", "-e", "nvim"]);
        compare(Logic.terminalCommand("/usr/bin/foot", ["nvim"]), ["/usr/bin/foot", "nvim"]);
    }

    function test_launchCommand() {
        compare(Logic.launchCommand(["a", "b c; rm"], false, ""), { command: ["a", "b c; rm"], error: "" });
        compare(Logic.launchCommand(["a"], true, "kitty").command, ["kitty", "-e", "a"]);
        compare(Logic.launchCommand(["a"], true, "").error, "launcher.error.terminal");
        compare(Logic.launchCommand([], false, "").error, "launcher.error.command");
    }

    function test_recentIds() {
        compare(Logic.recentIds({ a: { count: 3, last: 10 }, b: { count: 1, last: 30 }, c: { count: 2, last: 0 } }), ["b", "a"]);
        compare(Logic.recentIds(undefined), []);
    }

    // An action's app step is skipped while the application has a window.
    function test_isOpen() {
        compare(Logic.appKey("org.mozilla.firefox.desktop"), "firefox");
        compare(Logic.appKey(" Brave-Browser "), "brave-browser");
        const windows = [{ appId: "brave-browser", entryId: "brave-browser" }, { appId: "Code", entryId: "com.microsoft.VSCode" }, { appId: "steam", entryId: "" }];
        verify(Logic.isOpen("brave-browser.desktop", windows));
        verify(Logic.isOpen("com.microsoft.VSCode", windows));
        verify(Logic.isOpen("steam", windows));
        verify(Logic.isOpen("com.valvesoftware.Steam", windows));
        verify(!Logic.isOpen("kitty", windows));
        verify(!Logic.isOpen("", windows));
        verify(!Logic.isOpen("kitty", []));
        verify(!Logic.isOpen("kitty", null));
    }
}
