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
        // Within CommandRunner's limits: 64 arguments of 4096 characters.
        const names = [];
        for (let i = 0; i < Logic.MAX_PRUNE; i++)
            names.push(`2049-1234567-12345678-1796539262_9019061730${i}.json`);
        const args = Logic.pruneArgs("/c", names);
        verify(args.length + 4 <= 64);
        verify(args.every(a => a.length <= 4096));
        compare(args.slice(1).join("\n").split("\n"), names);
        const r = Logic.parseScan(scan(["w1-2\t5\t9\t/w/a.png", "t1-2-5-9.jpg", "t1-2-5-8.jpg", "t7-7-7-7.bad",
            `p1-2-5-9.json\t${JSON.stringify(samplePalette("#AA2020"))}`, `p1-2-5-1.json\t${JSON.stringify(samplePalette("#AA2020"))}`,
            "p1-2-5-2.json\t", "t1-2-5-9.pbad", "t3-3-3-3.pbad"]), "/w");
        // An invalid palette file goes too.
        compare(Logic.staleFiles(r.images, r.thumbs, r.bad, r.paletteFiles, r.paletteBad).sort(),
            ["1-2-5-1.json", "1-2-5-1.wallust", "1-2-5-2.json", "1-2-5-2.wallust", "1-2-5-8.jpg", "3-3-3-3.pbad", "7-7-7-7.bad"]);
        // Without palettes, as before.
        compare(Logic.staleFiles(r.images, r.thumbs, r.bad).sort(), ["1-2-5-8.jpg", "7-7-7-7.bad"]);
    }

    // A Wallust-shaped palette whose accents are all `accent`.
    function samplePalette(accent) {
        const p = { background: "#101010", foreground: "#EEEEEE" };
        for (let i = 0; i < 16; i++)
            p[`color${i}`] = i === 0 ? "#101010" : i === 7 || i === 8 || i === 15 ? "#CCCCCC" : accent;
        return p;
    }

    function test_palettes() {
        const ok = samplePalette("#3060c0");
        compare(Logic.parsePalette(JSON.stringify(ok)).color1, "#3060C0");
        compare(Logic.parsePalette("{"), null);
        compare(Logic.parsePalette("[]"), null);
        compare(Logic.parsePalette(JSON.stringify(Object.assign({}, ok, { color3: "red" }))), null);
        const missing = Object.assign({}, ok);
        delete missing.foreground;
        compare(Logic.parsePalette(JSON.stringify(missing)), null);

        const r = Logic.parseScan(scan(["w1-2\t5\t9\t/w/a.png", `p1-2-5-9.json\t${JSON.stringify(ok)}`,
            "p1-2-5-8.json\tnot json", `p../x.json\t${JSON.stringify(ok)}`, "t1-2-5-7.pbad"]), "/w");
        compare(r.palettes.size, 1);
        compare(r.palettes.get("1-2-5-9").color1, "#3060C0");
        verify(r.paletteBad.has("1-2-5-7"));
        verify(!r.bad.has("1-2-5-7"));

        const batch = Logic.parsePaletteBatch(`pal 1-2-3-4 ${JSON.stringify(ok)}\nnopal 1-2-3-5\npal 1-2-3-6 {}\npal ../x {}\nnoise\n`);
        compare(Array.from(batch.ok.keys()), ["1-2-3-4"]);
        compare(batch.bad, ["1-2-3-5", "1-2-3-6"]);

        compare(Logic.paletteArgs("/c", "/u/w.toml", "/t.json", [{ path: "/w/-x.png", key: "1-2-3-4" }]),
            ["/c", "/u/w.toml", "/t.json", "/w/-x.png", "1-2-3-4", ""]);
        compare(Logic.paletteArgs("/c", "/u/w.toml", "/t.json", [{ path: "/w/a.png", key: "1-2-3-4" }], "darkcomp16"),
            ["/c", "/u/w.toml", "/t.json", "/w/a.png", "1-2-3-4", "darkcomp16"]);
        compare(Logic.paletteArgs("/c", "/u/w.toml", "/t.json", [{ path: "/w/a.png", key: "1-2-3-4" }], "-x; rm"),
            ["/c", "/u/w.toml", "/t.json", "/w/a.png", "1-2-3-4", ""]);
        verify(Logic.paletteDirOk("/home/u/.cache/mao-shell/wallpapers"));
        verify(!Logic.paletteDirOk("/home/u/a\"b"));
        verify(!Logic.paletteDirOk("relative"));
    }

    function test_tones() {
        compare(Logic.toneOf("#D02020"), "red");
        compare(Logic.toneOf("#E07818"), "orange");
        compare(Logic.toneOf("#D8C020"), "yellow");
        compare(Logic.toneOf("#30A040"), "green");
        compare(Logic.toneOf("#20B0C0"), "cyan");
        compare(Logic.toneOf("#3060C0"), "blue");
        compare(Logic.toneOf("#7030C0"), "purple");
        compare(Logic.toneOf("#D040A0"), "pink");
        compare(Logic.toneOf("#808080"), "grey");
        compare(Logic.toneOf("#050505"), "grey");
        compare(Logic.tonesOf(samplePalette("#3060C0")), ["blue"]);
        compare(Logic.tonesOf(null), []);
        // Two families with enough accents each.
        const mixed = samplePalette("#3060C0");
        for (const k of ["color1", "color2", "color9", "color10"])
            mixed[k] = "#D02020";
        compare(Logic.tonesOf(mixed), ["red", "blue"]);
        // None with enough: the most common one.
        const spread = samplePalette("#808080");
        spread.color1 = "#D02020";
        compare(Logic.tonesOf(spread), ["grey"]);

        const sw = Logic.swatches([samplePalette("#3060C0"), samplePalette("#20409A"), mixed]);
        compare(sw.map(s => s.tone), ["red", "blue"]);
        compare(sw[1].color, "#3060C0");
        compare(Logic.swatches([]), []);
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
        for (const s of [Logic.SCAN_SCRIPT, Logic.THUMB_SCRIPT, Logic.PRUNE_SCRIPT, Logic.APPLY_SCRIPT, Logic.PATH_FILE_SCRIPT, Logic.PALETTE_SCRIPT])
            verify(s.includes("$1"));
    }

    function test_watchFilters() {
        const f = Logic.nameFilters();
        verify(f.includes("*.jpg") && f.includes("*.JPG") && f.includes("*.webp"));
        compare(f.length, 16);
        verify(Logic.WATCH_DELAY_MS >= 1000);
    }

    function test_variants() {
        const ok = { background: "#101010", foreground: "#F0F0F0" };
        for (let i = 0; i < 16; i++)
            ok[`color${i}`] = "#3060C0";
        compare(Logic.VARIANTS.map(v => v.id), ["normal", "complementary", "intense", "soft", "sober", "light"]);
        compare(Logic.VARIANTS[0].mode, "");
        verify(Logic.VARIANTS.slice(1).every(v => Logic.validMode(v.mode)));
        compare(Logic.variantOf("soft").mode, "softdark16");
        compare(Logic.variantOf("nope"), null);

        verify(Logic.validName("1-2-3-4"));
        verify(Logic.validName("1-2-3-4_5.soft"));
        verify(!Logic.validName("1-2-3-4.Soft"));
        verify(!Logic.validName("1-2-3-4./x"));
        verify(!Logic.validName("../1-2-3-4"));

        compare(Logic.variantArgs("/c/variants", "/u/w.toml", "/t.json", { path: "/w/a.png", key: "1-2-3-4" }, ["soft", "bogus"]),
            ["/c/variants", "/u/w.toml", "/t.json", "/w/a.png", "1-2-3-4.soft", "softdark16"]);

        const r = Logic.parseVariants(`pal 1-2-3-4.soft ${JSON.stringify(ok)}\npal 1-2-3-4.bogus ${JSON.stringify(ok)}\n`
            + `pal 9-9-9-9.light ${JSON.stringify(ok)}\nnopal 1-2-3-4.light\npal 1-2-3-4.sober {}\npal 1-2-3-4 ${JSON.stringify(ok)}\n`, "1-2-3-4");
        compare(Array.from(r.ok.keys()), ["soft"]);
        compare(r.ok.get("soft").color1, "#3060C0");
        compare(r.bad.sort(), ["light", "sober"]);

        // Normal is the palette itself; failures only when tried again.
        compare(Logic.missingVariants(undefined, undefined, () => false), ["complementary", "intense", "soft", "sober", "light"]);
        compare(Logic.missingVariants(new Set(["soft", "light"]), new Set(["intense"]), () => false), ["complementary", "sober"]);
        compare(Logic.missingVariants(new Set(["soft"]), new Set(["intense"]), id => id === "intense"), ["complementary", "intense", "sober", "light"]);

        const split = Logic.splitPaletteBatch(`pal 1-2-3-4 ${JSON.stringify(ok)}\npal 1-2-3-4.soft ${JSON.stringify(ok)}\n`
            + `nopal 1-2-3-4.light\nnopal 1-2-3-5\npal 1-2-3-4.bogus ${JSON.stringify(ok)}\n`);
        compare(Array.from(split.palettes.keys()), ["1-2-3-4"]);
        compare(split.bad, ["1-2-3-5"]);
        compare(Array.from(split.variants.get("1-2-3-4").keys()), ["soft"]);
        compare(split.variantBad.get("1-2-3-4"), ["light"]);

        // Scanned: made and failed variants of each image; stale ones go.
        const sc = Logic.parseScan("w1-2\t5\t9\t/w/a.png\u0000v1-2-5-9.soft.json\u0000v1-2-5-9.light.pbad\u0000v1-2-5-9.bogus.json\u0000v../x.soft.json\u0000v7-7-7-7.soft.json\u0000", "/w");
        compare(Array.from(sc.variants.get("1-2-5-9")), ["soft"]);
        compare(Array.from(sc.variantBad.get("1-2-5-9")), ["light"]);
        compare(sc.variantFiles.length, 3);
        compare(Logic.staleFiles(sc.images, new Set(), new Set(), [], [], sc.variantFiles),
            ["variants/7-7-7-7.soft.json", "variants/7-7-7-7.soft.wallust"]);
    }

    // palette.style (P5-014): the variant applied on every wallpaper change.
    function test_style() {
        compare(Logic.styleOf(""), "");
        compare(Logic.styleOf("normal"), "");
        compare(Logic.styleOf("soft"), "soft");
        compare(Logic.styleOf("bogus"), "");
        compare(Logic.styleOf(undefined), "");
        compare(Logic.styleOf(3), "");

        const image = { path: "/w/a.png", key: "1-2-3-4" };
        compare(Logic.wallustApplyArgs("/w/a.png", "/c", "/c/variants", image, ""), ["/w/a.png", "/c/1-2-3-4.wallust", ""]);
        compare(Logic.wallustApplyArgs("/w/a.png", "/c", "/c/variants", image, "normal"), ["/w/a.png", "/c/1-2-3-4.wallust", ""]);
        compare(Logic.wallustApplyArgs("/w/a.png", "/c", "/c/variants", image, "light"), ["/w/a.png", "/c/variants/1-2-3-4.light.wallust", "light16"]);
        compare(Logic.wallustApplyArgs("/w/a.png", "/c", "/c/variants", null, "light"), ["/w/a.png", "", "light16"]);
        compare(Logic.wallustApplyArgs("/w/a.png", "/c", "/c/variants", image, "bogus"), ["/w/a.png", "/c/1-2-3-4.wallust", ""]);
        compare(Logic.withWallustDir(["sh", "-c", "x"], ""), ["sh", "-c", "x"]);
        compare(Logic.withWallustDir(["sh", "-c", "x"], "/n/w"), ["env", "MAO_WALLUST_DIR=/n/w", "XDG_CACHE_HOME=/n/w/cache", "sh", "-c", "x"]);
    }
}
