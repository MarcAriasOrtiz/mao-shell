import QtTest
import "../../../services/system/cleanupLogic.js" as Logic

TestCase {
    name: "CleanupLogic"

    function test_scan() {
        const items = Logic.parseScan("trash\tdeep\tuser\tready\t10\nspotify\tsafe\tuser\tbusy\t300\nlogs\tsafe\troot\tready\t20\nhome\tsafe\tuser\tready\t9\nbrave\tsafe\tuser\tready\t-1\nbrave\tsafe\n");
        compare(items.map(i => i.id), ["spotify", "logs", "trash"]);
        compare(items[0], { id: "spotify", level: "safe", owner: "user", state: "busy", bytes: 300 });
        compare(Logic.sum(items), 330);
        compare(Logic.parseScan(undefined), []);
        const chosen = Logic.choose(items, ["spotify", "logs", "trash", "home"]);
        compare(chosen.user.map(i => i.id), ["trash"]);
        compare(chosen.root.map(i => i.id), ["logs"]);
    }

    function test_clean() {
        compare(Logic.parseClean("freed\ttrash\t10\nbusy\tspotify\t0\nfailed\tbrave\t5\nfreed\thome\t99\n"),
            { freed: 15, busy: ["spotify"], failed: ["brave"] });
    }

    function test_history() {
        const history = Logic.parseHistory("1000\ttrash\t10\n1030\tspotify\t20\n1080\ttrash\t1\nx\ttrash\t5\n5000\tlogs\t7\n");
        compare(history, [{ time: 5000000, freed: 7, ids: ["logs"] }, { time: 1000000, freed: 31, ids: ["trash", "spotify"] }]);
        compare(Logic.parseHistory(""), []);
    }

    function test_size() {
        compare(Logic.size(0), "0 B");
        compare(Logic.size(1536), "1.5 KB");
        compare(Logic.size(1048575), "1.0 MB");
        compare(Logic.size(21455405056), "20 GB");
        compare(Logic.size(NaN), "0 B");
    }

    function test_command() {
        compare(Logic.terminalCommand("/x/c.sh", ["logs", "packages"], "close").slice(3), ["sh", "/x/c.sh", "close", "logs", "packages"]);
    }
}
