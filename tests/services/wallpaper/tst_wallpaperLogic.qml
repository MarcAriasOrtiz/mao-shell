import QtQuick
import QtTest
import "../../../services/wallpaper/wallpaperLogic.js" as Logic

TestCase {
    name: "WallpaperLogic"

    function scan(records) {
        return records.join("\u0000") + "\u0000";
    }

    function test_expandPath() {
        compare(Logic.expandPath("~/Pictures/Wallpapers/", "/home/u"), "/home/u/Pictures/Wallpapers");
        compare(Logic.expandPath("~", "/home/u/"), "/home/u");
        compare(Logic.expandPath("/data/walls", "/home/u"), "/data/walls");
        compare(Logic.expandPath("relative/dir", "/home/u"), "");
        compare(Logic.expandPath("", "/home/u"), "");
        compare(Logic.expandPath("/a\nb", "/home/u"), "");
        compare(Logic.expandPath("/", "/home/u"), "/");
    }

    function test_parseScan() {
        const out = scan([
            "w2049-11\t1000\t1700000000.5\t/w/b/Zeta 10.png",
            "w2049-13\t3000\t1700000002\t/w/a 10.jpg",
            // A link to an image already listed, and a link listed before its image.
            "l2049-11\t1000\t1700000000.5\t/w/link.png",
            "l2049-12\t2000\t1700000001\t/w/a link.jpg",
            // Empty, outside the root, malformed.
            "w2049-14\t0\t1700000003\t/w/empty.png",
            "w2049-15\t10\t1700000003\t/other/x.png",
            "w2049-16\tbig\t1700000003\t/w/y.png",
            "wbad",
            "w2049-12\t2000\t1700000001\t/w/a 2.jpg",
            "w2049-17\t10\t1700000004\t/w/tab\there $(id).jpg",
            "t2049-12-2000-1700000001.jpg",
            "t2049-13-3000-1700000002.bad",
            "t../../etc.jpg",
            "tnot-a-key.jpg"
        ]);
        const r = Logic.parseScan(out, "/w");
        compare(r.images.map(i => i.rel), ["a 2.jpg", "a 10.jpg", "b/Zeta 10.png", "tab\there $(id).jpg"]);
        compare(r.images[2], { path: "/w/b/Zeta 10.png", rel: "b/Zeta 10.png", name: "Zeta 10", key: "2049-11-1000-1700000000_5" });
        verify(r.thumbs.has("2049-12-2000-1700000001"));
        verify(r.bad.has("2049-13-3000-1700000002"));
        compare(r.thumbs.size, 1);
        verify(!r.truncated);
        compare(Logic.missing(r.images, r.thumbs, r.bad).map(i => i.rel), ["b/Zeta 10.png", "tab\there $(id).jpg"]);
    }

    function test_stale() {
        const r = Logic.parseScan(scan(["w1-2\t5\t9\t/w/a.png", "t1-2-5-9.jpg", "t1-2-5-8.jpg", "t7-7-7-7.bad"]), "/w");
        compare(Logic.staleFiles(r.images, r.thumbs, r.bad).sort(), ["1-2-5-8.jpg", "7-7-7-7.bad"]);
    }

    function test_batch() {
        const images = [{ path: "/w/-rf x.png", key: "1-2-3-4" }, { path: "/w/b[1].jpg", key: "1-3-3-4" }];
        compare(Logic.batchArgs("/c", images), ["/c", "400", "82", "/w/-rf x.png", "1-2-3-4", "/w/b[1].jpg", "1-3-3-4"]);
        compare(Logic.parseBatch("ok 1-2-3-4\nbad 1-3-3-4\nok ../x\nnoise\n"), { ok: ["1-2-3-4"], bad: ["1-3-3-4"] });
    }

    function test_filter() {
        const images = Logic.parseScan(scan(["w1-1\t1\t1\t/w/Naturaleza/Montaña nevada.jpg", "w1-2\t1\t1\t/w/anime/city.png"]), "/w").images;
        compare(Logic.filter(images, "montana").map(i => i.name), ["Montaña nevada"]);
        compare(Logic.filter(images, "NATURALEZA nev").length, 1);
        compare(Logic.filter(images, "anime city").map(i => i.name), ["city"]);
        compare(Logic.filter(images, "  ").length, 2);
        compare(Logic.filter(images, "zzz").length, 0);
    }

    function test_current() {
        compare(Logic.currentFrom(": HDMI-A-1: 3440x1440, scale: 1, currently displaying: image: /w/a b.png\n"), "/w/a b.png");
        compare(Logic.currentFrom(": DP-1: 1920x1080, scale: 1, currently displaying: color: 000000\n"), "");
        compare(Logic.currentFrom(""), "");
    }

    function test_pickRandom() {
        const images = [{ path: "/w/a" }, { path: "/w/b" }, { path: "/w/c" }];
        compare(Logic.pickRandom(images, "", 0).path, "/w/a");
        compare(Logic.pickRandom(images, "", 0.9999).path, "/w/c");
        // Never the current one when there is another.
        for (const r of [0, 0.4, 0.99])
            verify(Logic.pickRandom(images, "/w/b", r).path !== "/w/b");
        compare(Logic.pickRandom([{ path: "/w/a" }], "/w/a", 0.5).path, "/w/a");
        compare(Logic.pickRandom([], "", 0.5), null);
    }

    function test_scripts() {
        compare(Logic.extensionArgs().slice(0, 5), ["-iname", "*.jpg", "-o", "-iname", "*.jpeg"]);
        compare(Logic.applyArgs("/w/a.png", false), ["/w/a.png", "any", "2", "60", ".43,1.19,1,.4"]);
        compare(Logic.applyArgs("/w/a.png", true)[1], "none");
        // Paths are arguments, never part of a script.
        for (const s of [Logic.SCAN_SCRIPT, Logic.THUMB_SCRIPT, Logic.PRUNE_SCRIPT, Logic.APPLY_SCRIPT, Logic.PATH_FILE_SCRIPT])
            verify(s.includes("$1"));
    }
}
