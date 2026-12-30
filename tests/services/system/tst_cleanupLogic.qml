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

    function test_lines() {
        compare(Logic.parseDisk("disk\t5\t10\nlogs\t1"), { used: 5, size: 10 });
        compare(Logic.parseDisk("logs\t1"), null);
        compare(Logic.parseContents("10\ta b.zst\nx\n3\tc\n"), [{ name: "a b.zst", bytes: 10 }, { name: "c", bytes: 3 }]);
        compare(Logic.parseProgress("progress\ttrash\t7"), { id: "trash", bytes: 7 });
        compare(Logic.parseProgress("progress\thome\t7"), null);
        compare(Logic.parseProgress("freed\ttrash\t7"), null);
    }

    function test_map() {
        const items = Logic.ordered([{ id: "packages", level: "deep", bytes: 18e9 }, { id: "spotify", level: "safe", bytes: 21e9 }, { id: "chrome", level: "safe", bytes: 5 }]);
        compare(items.map(i => i.id), ["spotify", "chrome", "packages"]);
        const unit = Logic.squareSize(items, 532);
        compare(unit, 100 * 1048576);
        const squares = Logic.squares(items, unit);
        verify(squares.length <= 532 && squares.length > 200, squares.length);
        // One square at least, and half of them gone with half removed.
        compare(squares.filter(s => s.id === "chrome").length, 1);
        const songs = squares.filter(s => s.id === "spotify");
        verify(Math.abs(songs.filter(s => s.keep >= 0.5).length / songs.length - 0.5) < 0.02);
        verify(songs.every(s => s.keep < 1));
        compare(Logic.map(items, 532), { unit: unit, squares: squares });
        compare(Logic.squareSize([], 532), 1024);
        compare(Logic.COLOUR_ORDER.slice().sort(), Logic.IDS.slice().sort());
    }

    function test_large() {
        const files = Logic.parseLarge("300\t1700000000.5\t/home/u/Videos/a b.mkv\u0000200\t1600000000\t/home/user2/c\u0000x\t1\t/d\u0000", "/home/u/");
        compare(files, [{ path: "/home/u/Videos/a b.mkv", name: "a b.mkv", bytes: 300, modified: 1700000000000, folder: "~/Videos" },
            { path: "/home/user2/c", name: "c", bytes: 200, modified: 1600000000000, folder: "/home/user2" }]);
        compare(Logic.parseLarge("", "/home/u"), []);
        compare(Logic.parseDiscard("moved\t10\nmoved\t5\nbusy\t7\nfailed\t0\nother\t9\n"), { moved: 2, bytes: 15, busy: 1, failed: 1 });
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
