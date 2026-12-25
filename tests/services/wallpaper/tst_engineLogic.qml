import QtQuick
import QtTest
import "../../../services/wallpaper/engineLogic.js" as Logic
import "../../../services/wallpaper/wallpaperLogic.js" as Wallpapers

TestCase {
    name: "EngineLogic"

    function record(id, data) {
        return `${id}\t${typeof data === "string" ? data : JSON.stringify(data)}\u0000`;
    }

    function test_parseScan() {
        const scan = Logic.parseScan("\t/lib\u0000" + record("20", { type: "Video", title: "Lluvia 10", file: "a.mp4", preview: "preview.gif" })
            + record("10", "\uFEFF" + JSON.stringify({ type: "scene", title: "Lluvia 2", file: "scene.json", preview: "../x.jpg" }))
            + record("30", { type: "web", title: "Web\npage", file: "index.html", preview: "p.jpg" })
            // Without a type or a file, broken, hostile folder name.
            + record("40", { title: "Cute", preview: "p.jpg" }) + record("50", { type: "scene" }) + record("60", "{") + record("a b;c", { type: "scene", file: "x" }));
        const r = scan.items;
        compare(scan.folder, "/lib");
        compare(r.map(i => i.engine), ["10", "20", "30"]);
        compare(r[1], { engine: "20", type: "video", name: "Lluvia 10", rel: "Lluvia 10", dir: "/lib/20", file: "a.mp4", preview: "/lib/20/preview.gif", supported: true });
        compare(r[0].preview, "");
        compare(r[2].name, "Web page");
        verify(!r[2].supported);
        compare(Logic.parseScan(""), { folder: "", items: [] });
        // One the program is known to draw wrong.
        verify(!Logic.parseScan(record("2910304398", { type: "scene", file: "x" })).items[0].supported);
    }

    function test_entries() {
        const items = [{ engine: "1", preview: "/p1" }, { engine: "2", preview: "/p2" }];
        const e = Logic.entries(items, [{ path: "/s/2.jpg", name: "2", key: "1-2-3-4" }]);
        compare([e[0].path, e[0].key, e[1].path, e[1].key], ["/p1", "", "/s/2.jpg", "1-2-3-4"]);
    }

    function test_command() {
        const scene = { type: "scene", dir: "/lib/1" };
        const c = Logic.command(scene, ["A", "B"], { fps: 45, mouse: true, parallax: true }, "/c.jpg");
        compare(c, ["linux-wallpaperengine", "--silent", "--layer", "background", "--fps", "45", "--screenshot", "/c.jpg", "--screenshot-delay", "30",
            "--screen-root", "A", "--scaling", "fill", "--bg", "/lib/1", "--screen-root", "B", "--scaling", "fill", "--bg", "/lib/1"]);
        const v = Logic.command({ type: "video", dir: "/lib/2" }, ["A"], { mouse: false, parallax: false }, "/c.jpg");
        verify(["--silent", "--no-audio-processing", "--disable-mouse", "--disable-parallax"].every(a => v.includes(a)));
        compare(v[v.indexOf("--fps") + 1], "30");
        // Always silent; a video gets no sound server at all.
        compare(Logic.startCommand({ type: "video", dir: "/x" }, ["A"], {}, "/c.jpg")[8], "1");
        compare(Logic.startCommand(scene, ["A"], {}, "/c.jpg")[8], "0");
    }

    function test_assets() {
        compare(Logic.assetsOf("/s/steamapps/workshop/content/431960"), "/s/steamapps/common/wallpaper_engine/assets");
        compare(Logic.assetsOf("/other/folder"), "");
        const c = Logic.command({ type: "scene", dir: "/x" }, ["A"], { assets: "/a" }, "/c.jpg");
        compare(c[c.indexOf("--assets-dir") + 1], "/a");
    }

    function test_fps() {
        compare([Logic.fpsOf(60), Logic.fpsOf("x"), Logic.fpsOf(0), Logic.fpsOf(undefined), Logic.fpsOf(9999)], [60, 30, 30, 30, 30]);
    }

    function test_still() {
        const s = Logic.parseStill("38-120\t5000\t1700000000.25\n", "/s/7.jpg", { engine: "7" });
        compare(s, { path: "/s/7.jpg", rel: "7", name: "7", key: "38-120-5000-1700000000_25", source: "/s/small/7.jpg" });
        verify(Wallpapers.validKey(s.key));
        compare(Logic.parseStill("", "/s/7.jpg", { engine: "7" }), null);
        // The scan of the thumbnails finds the same one, and keeps its files.
        const scan = Wallpapers.parseScan("s38-120\t5000\t1700000000.25\t/s/7.jpg\u0000", "/w");
        compare(scan.stills, [s]);
        compare(scan.images, []);
        compare(Wallpapers.paletteArgs("/c", "/w.toml", "/t", scan.stills)[3], "/s/small/7.jpg");
        compare(Wallpapers.wallustApplyArgs(s.path, "/c", "/c/v", s, "")[0], "/s/small/7.jpg");
    }
}
