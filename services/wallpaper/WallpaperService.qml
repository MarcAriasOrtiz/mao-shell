pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import Qt.labs.folderlistmodel
import qs.core
import qs.services.config
import qs.services.theme
import "wallpaperLogic.js" as Logic

// Wallpapers (COMPONENT_SPECS.md §20): the images below one configurable
// root, their thumbnails and applying one to every monitor.
//
// Applying (decided 2026-12-02): `awww img` for all monitors (awww-daemon is
// started first when it is not running), then the palette. With
// `wallpaper.paletteScript` set, the path is first written to
// `wallpaper.pathFile` (when set) and the script runs: that is how the
// user's own Wallust script (it reads the path from a file) is reused,
// unchanged. Without a script, `wallust run -s <path>` runs. ThemeService then
// follows the palette Wallust writes. rEFInd and SDDM are not touched.
//
//   - status: "initializing", "ready" or "unavailable" (awww missing);
//   - scanStatus: "idle", "scanning", "ready", "missing" (the root is not a
//     folder), "unset" (no root) or "error"; refresh() scans again (views
//     call it when they open; nothing is polled). The root folder is watched
//     (user request, 2026-12-06): when images are added or removed there it
//     is scanned again WATCH_DELAY_MS later, also once at start, so the
//     thumbnails and palettes of new images are made in the background
//     without opening the selector. Subfolders are not watched; their new
//     images are found at the next scan;
//   - images: [{ path, rel, name, key }], sorted; truncated: more than
//     MAX_IMAGES were found;
//   - thumbnails are made in the background, two batches at a time and at a
//     lower priority, and kept in $XDG_CACHE_HOME/mao-shell/wallpapers; a
//     changed original gets a new one, and those of removed or changed
//     images are deleted after a scan. thumbUrl(key) (bind thumbsVersion),
//     invalid(key): the image could not be read; thumbsPending;
//   - palettes: the Wallust palette of each image is made ahead of time in
//     the background (one batch at a time, lowest priority, every image) with the user's Wallust settings and a temporary
//     Wallust cache, and kept next to the thumbnails as <key>.json (for
//     mao-shell) and <key>.wallust (Wallust's own, for `wallust cs`). A
//     palette that failed is tried again once per shell run. paletteOf(key), tonesOf(key) (colour
//     families, for the filter) and swatches (the filter's colours, from
//     those palettes); bind palettesVersion. palettesPending;
//     palettesStatus: "ready" or "unavailable" (no Wallust);
//   - variants (P5-014): after the palettes, the Wallust variants of every
//     image's palette (wallpaperLogic VARIANTS, Normal being the palette
//     itself) are made the same way, one image at a time, and kept in
//     <thumbDir>/variants as "<key>.<variant>.json" and ".wallust" until the
//     image goes; so each is made once. variantIds(key) (bind
//     variantsVersion), variantsPending, prioritize(key) puts an image's
//     first (the current wallpaper's);
//   - current: the image awww shows; apply(path) returns "" or a
//     translation key; applying, applyError. When the image's palette is
//     ready, the theme takes it as soon as awww shows the image
//     (ThemeService.adoptPalette); the palette step then runs as before;
//   - stills: the still images of the animated wallpapers ([{ path, rel, name,
//     key }] in stillDir, named by workshop id; EngineService). Not part of
//     the gallery, but with palettes and variants like its images;
//     applyStill(still) applies one, isStill(path), currentImage: the entry
//     of the image awww shows, of either kind, or null. applyStarted(path)
//     comes before awww runs, wallpaperSet(path) when it shows the image;
//   - style (P5-014, palette.style): the Wallust variant applied whenever the
//     wallpaper changes, "" for the user's own Wallust mode. With a variant,
//     the theme takes the variant's kept palette and Wallust applies the
//     kept "<key>.<variant>.wallust" (`wallust run -p <mode>` while it is not
//     made); with a palette script, the script runs first, as always, and
//     the variant is applied after it. applyStyle(style) applies a style to
//     the current wallpaper without touching awww.
//
// Paths go to the scripts only as arguments. Tests and nested sessions set
// MAO_SHELL_WALLPAPER_SCRIPT and MAO_SHELL_WALLPAPER_PATH_FILE (fakes that
// override the settings), MAO_SHELL_AWWW_CACHE (awww's cache directory) and
// MAO_SHELL_WALLUST_DIR (a Wallust configuration directory of their own, for
// applying palettes without touching the user's templates).
//
// IPC: `qs ipc call wallpaper refresh`, `status`, `images <query>`,
// `apply <path>`.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string folder: Logic.expandPath(ConfigService.values.wallpaper?.directory ?? "", root.home)
    // Nested sessions give a private one (MAO_SHELL_WALLPAPER_CACHE).
    readonly property string thumbDir: Quickshell.env("MAO_SHELL_WALLPAPER_CACHE")
        || `${Quickshell.env("XDG_CACHE_HOME") || `${root.home}/.cache`}/mao-shell/wallpapers`
    readonly property string paletteScript: Quickshell.env("MAO_SHELL_WALLPAPER_SCRIPT")
        || Logic.expandPath(ConfigService.values.wallpaper?.paletteScript ?? "", root.home)
    readonly property string pathFile: Quickshell.env("MAO_SHELL_WALLPAPER_PATH_FILE")
        || Logic.expandPath(ConfigService.values.wallpaper?.pathFile ?? "", root.home)
    readonly property string awwwCache: Quickshell.env("MAO_SHELL_AWWW_CACHE") || ""
    // The user's Wallust settings and the mao-shell template, for the palettes.
    readonly property string wallustConfig: Quickshell.env("MAO_SHELL_WALLUST_CONFIG")
        || `${Quickshell.env("XDG_CONFIG_HOME") || `${root.home}/.config`}/wallust/wallust.toml`
    readonly property string wallustTemplate: Quickshell.shellPath("config/wallust/mao-shell.json")
    readonly property string variantDir: `${root.thumbDir}/variants`
    readonly property string stillDir: `${root.thumbDir}/stills`
    readonly property bool reducedMotion: ConfigService.values.accessibility?.reducedMotion ?? false
    readonly property string style: Logic.styleOf(ConfigService.values.palette?.style)
    readonly property string wallustDir: Quickshell.env("MAO_SHELL_WALLUST_DIR") || ""

    readonly property string status: d.awww === null ? "initializing" : d.awww ? "ready" : "unavailable"
    readonly property string errorString: d.awww === false ? "awww is not installed" : ""
    readonly property string scanStatus: d.scanStatus
    readonly property var images: d.images
    readonly property var stills: d.stills
    readonly property var currentImage: d.current === "" ? null : d.known().find(i => i.path === d.current) ?? null
    readonly property bool truncated: d.truncated
    readonly property int thumbsVersion: d.thumbsVersion
    readonly property int thumbsPending: d.queue.length + d.inFlight
    readonly property bool thumbnailer: d.thumbnailer
    readonly property string current: d.current
    readonly property bool applying: d.applyStep !== ""
    readonly property int palettesVersion: d.palettesVersion
    readonly property int palettesPending: d.paletteQueue.length + d.paletteInFlight
    readonly property int variantsVersion: d.variantsVersion
    // Images whose variants are still to be made.
    readonly property int variantsPending: d.variantQueue.length + (paletter.variants ? 1 : 0)
    readonly property string palettesStatus: !d.wallust || !Logic.paletteDirOk(root.thumbDir) ? "unavailable" : "ready"
    // [{ tone, color }]: the colour families of the images' palettes.
    readonly property var swatches: d.swatches

    // `path` is about to be given to awww.
    signal applyStarted(string path)
    // awww shows `path`; the palette step follows.
    signal wallpaperSet(string path)
    readonly property string applyError: d.applyError

    function refresh(): bool {
        if (root.folder === "") {
            d.scanStatus = "unset";
            d.setImages([]);
            return false;
        }
        querier.run();
        if (scanner.running) {
            d.rescan = true;
            return true;
        }
        d.scanned = root.folder;
        scanner.command = ["sh", "-c", Logic.SCAN_SCRIPT, "sh", root.folder, root.thumbDir, String(Logic.MAX_IMAGES)].concat(Logic.extensionArgs());
        if (!scanner.run()) {
            d.scanStatus = "error";
            return false;
        }
        d.scanStatus = "scanning";
        return true;
    }

    // The images that match `query` and, unless "", have the colour family
    // `tone`.
    function filter(query: string, tone: string): var {
        const list = Logic.filter(d.images, query).filter(i => !d.bad.has(i.key));
        return (tone ?? "") === "" ? list : list.filter(i => Logic.tonesOf(d.palettes.get(i.key)).includes(tone));
    }

    // A random image among those that match `query` and `tone` (every image
    // for ""), other than the current one when there is another; null when
    // none.
    function randomImage(query: string, tone: string): var {
        return Logic.pickRandom(root.filter(query, tone), d.current, Math.random());
    }

    function randomPath(query: string, tone: string): string {
        return root.randomImage(query, tone)?.path ?? "";
    }

    // { background, foreground, color0..color15 } or null while not made.
    function paletteOf(key: string): var {
        void root.palettesVersion;
        return d.palettes.get(key) ?? null;
    }

    // The variants made for an image: a Set of ids (Normal not included).
    function variantIds(key: string): var {
        void root.variantsVersion;
        return d.variants.get(key) ?? new Set();
    }

    // Makes `key`'s palette and variants next (the current wallpaper's).
    function prioritize(key: string) {
        const first = list => {
            const i = list.findIndex(x => x.key === key);
            return i <= 0 ? list : [list[i]].concat(list.slice(0, i), list.slice(i + 1));
        };
        d.paletteQueue = first(d.paletteQueue);
        d.variantQueue = first(d.variantQueue);
    }

    function tonesOf(key: string): var {
        void root.palettesVersion;
        return Logic.tonesOf(d.palettes.get(key));
    }

    function thumbUrl(key: string): string {
        void root.thumbsVersion;
        return d.thumbs.has(key) ? `file://${root.thumbDir}/${key}.jpg` : "";
    }

    function invalid(key: string): bool {
        void root.thumbsVersion;
        return d.bad.has(key);
    }

    function apply(path: string): string {
        return root.start(path, false);
    }

    // As apply, without awww's transition: for the selector, which already
    // shows the image full size (P5-005, user request 2026-12-06).
    function applyNow(path: string): string {
        return root.start(path, true);
    }

    // Applies the still image of an animated wallpaper, just made or kept.
    function applyStill(still: var): string {
        if (!root.isStill(still?.path ?? "") || !Logic.validKey(still.key))
            return "wallpaper.error.notFound";
        if (!d.stills.some(s => s.path === still.path && s.key === still.key)) {
            d.stills = d.stills.filter(s => s.path !== still.path).concat([still]);
            // Before the first scan the kept palettes are not known yet.
            if (d.scanStatus === "ready")
                d.queuePalettes();
        }
        return root.start(still.path, true);
    }

    function isStill(path: string): bool {
        return path.startsWith(`${root.stillDir}/`);
    }

    // Applies the palette of `style` (palette.style) to the current wallpaper,
    // without awww: "" or a translation key. ThemeService is left to the
    // caller (PaletteService has the variant's palette) and to Wallust's file.
    // While a wallpaper is being applied, the style chosen last is applied
    // when it ends.
    function applyStyle(style: string): string {
        if (root.status !== "ready")
            return "wallpaper.error.unavailable";
        const image = root.currentImage;
        if (image === null || d.bad.has(image.key))
            return "wallpaper.error.notFound";
        if (d.applyStep !== "") {
            d.pendingStyle = style;
            return "";
        }
        d.applyError = "";
        d.applying = d.current;
        d.style = Logic.styleOf(style);
        d.paletteStep(d.style !== "");
        return d.applyStep === "" ? d.applyError : "";
    }

    function start(path: string, instant: bool): string {
        if (root.status !== "ready")
            return "wallpaper.error.unavailable";
        const image = d.known().find(i => i.path === path);
        if (image === undefined || d.bad.has(image.key))
            return "wallpaper.error.notFound";
        if (d.applyStep !== "")
            return "wallpaper.error.busy";
        d.applyError = "";
        d.applying = path;
        d.style = root.style;
        d.peek = null;
        d.applyStep = "awww";
        const key = image.key;
        if (d.style !== "" && (d.variants.get(key)?.has(d.style) ?? false)) {
            peeker.path = path;
            peeker.command = ["cat", "--", `${root.variantDir}/${key}.${d.style}.json`];
            peeker.run();
        }
        applier.command = d.withCache(["sh", "-c", Logic.APPLY_SCRIPT, "sh"].concat(Logic.applyArgs(path, root.reducedMotion || instant)));
        if (!applier.run()) {
            d.end("wallpaper.error.failed");
            return "wallpaper.error.failed";
        }
        root.applyStarted(path);
        console.info(log, `applying a wallpaper (${d.images.length} in the gallery)`);
        return "";
    }

    QtObject {
        id: d

        // null until checked.
        property var awww: null
        property bool thumbnailer: false
        property string scanStatus: "idle"
        property string scanned: ""
        property bool rescan: false
        property var images: []
        property var stills: []
        property bool truncated: false
        property var thumbs: new Set()
        property var bad: new Set()
        property int thumbsVersion: 0
        property var queue: []
        property int inFlight: 0
        property var palettes: new Map()
        property var paletteBad: new Set()
        // Failed palettes already tried again in this shell run (a failure
        // can be passing, such as a full disk).
        property var paletteRetried: new Set()
        property var paletteQueue: []
        property int paletteInFlight: 0
        // key -> Set of variant ids made, or failed.
        property var variants: new Map()
        property var variantBad: new Map()
        // "<key>.<id>" failures already tried again in this shell run.
        property var variantRetried: new Set()
        property var variantQueue: []
        property int variantsVersion: 0
        property int palettesVersion: 0
        property var swatches: []
        property bool wallust: false
        property string current: ""
        property string applying: ""
        property string applyStep: ""
        property string applyError: ""
        // The style of the apply in progress, and its variant's palette once
        // read ({ path, palette }).
        property string style: ""
        property var peek: null
        // The variant's palette is pinned on screen while the palette script
        // writes the user's own one (until the variant is applied over it).
        property bool pinned: false
        // A style chosen while busy (null: none).
        property var pendingStyle: null

        function adopt(palette: var) {
            if (d.style !== "" && root.paletteScript !== "")
                d.pinned = ThemeService.pinPalette(palette);
            else
                ThemeService.adoptPalette(palette);
        }

        // Every image that can be applied: the gallery's and the stills.
        function known(): var {
            return d.images.concat(d.stills);
        }

        function setImages(list: var) {
            d.images = list;
        }

        // awww reads and writes its cache under XDG_CACHE_HOME.
        function withCache(command: var): var {
            return root.awwwCache === "" ? command : ["env", `XDG_CACHE_HOME=${root.awwwCache}`].concat(command);
        }

        // The apply chain ends: "" when it went well, else a translation key.
        function end(key: string) {
            if (d.pinned) {
                d.pinned = false;
                ThemeService.unpinPalette();
            }
            d.applyError = key;
            d.applyStep = "";
            d.applying = "";
            if (d.pendingStyle !== null) {
                const style = d.pendingStyle;
                d.pendingStyle = null;
                Qt.callLater(() => root.applyStyle(style));
            }
        }

        function nextBatch(worker: var) {
            if (!d.thumbnailer || worker.running || d.queue.length === 0)
                return;
            const batch = d.queue.slice(0, Logic.BATCH);
            d.queue = d.queue.slice(Logic.BATCH);
            worker.keys = batch.map(i => i.key);
            worker.command = ["nice", "-n", "10", "sh", "-c", Logic.THUMB_SCRIPT, "sh"].concat(Logic.batchArgs(root.thumbDir, batch));
            if (worker.run())
                d.inFlight += batch.length;
            else
                d.queue = [];
        }

        function startThumbs() {
            d.nextBatch(workerA);
            d.nextBatch(workerB);
        }

        function palettesUpdated() {
            const stills = new Set(d.stills.map(s => s.key));
            d.swatches = Logic.swatches(Array.from(d.palettes.entries()).filter(e => !stills.has(e[0])).map(e => e[1]));
            d.palettesVersion += 1;
        }

        function queuePalettes() {
            const busy = new Set(paletter.keys);
            const current = root.currentImage?.key ?? "";
            const known = d.known();
            d.paletteQueue = root.palettesStatus !== "ready" ? []
                : known.filter(i => !d.palettes.has(i.key) && !d.paletteBad.has(i.key) && !d.bad.has(i.key) && !busy.has(i.key));
            // Images whose palette is being made now are queued too: their
            // variants come after it (nextPalettes skips any still without one).
            d.variantQueue = root.palettesStatus !== "ready" ? []
                : known.filter(i => !d.bad.has(i.key) && !d.paletteBad.has(i.key) && !(paletter.variants && busy.has(i.key)) && d.missingVariants(i.key).length > 0);
            if (current !== "")
                root.prioritize(current);
            d.nextPalettes();
        }

        function missingVariants(key: string): var {
            return Logic.missingVariants(d.variants.get(key), d.variantBad.get(key), id => !d.variantRetried.has(`${key}.${id}`));
        }

        function nextPalettes() {
            if (root.palettesStatus !== "ready" || paletter.running)
                return;
            if (d.paletteQueue.length > 0) {
                const batch = d.paletteQueue.slice(0, Logic.PALETTE_BATCH);
                d.paletteQueue = d.paletteQueue.slice(Logic.PALETTE_BATCH);
                paletter.keys = batch.map(i => i.key);
                paletter.variants = false;
                paletter.command = ["nice", "-n", "19", "sh", "-c", Logic.PALETTE_SCRIPT, "sh"]
                    .concat(Logic.paletteArgs(root.thumbDir, root.wallustConfig, root.wallustTemplate, batch));
                if (paletter.run())
                    d.paletteInFlight = batch.length;
                else
                    d.paletteQueue = [];
                return;
            }
            // Then the variants, one image at a time, once its palette is made.
            while (d.variantQueue.length > 0) {
                const image = d.variantQueue[0];
                d.variantQueue = d.variantQueue.slice(1);
                const ids = d.palettes.has(image.key) ? d.missingVariants(image.key) : [];
                if (ids.length === 0)
                    continue;
                for (const id of ids)
                    d.variantRetried.add(`${image.key}.${id}`);
                paletter.keys = [image.key];
                paletter.variants = true;
                paletter.command = ["nice", "-n", "19", "sh", "-c", Logic.PALETTE_SCRIPT, "sh"]
                    .concat(Logic.variantArgs(root.variantDir, root.wallustConfig, root.wallustTemplate, image, ids));
                if (!paletter.run())
                    d.variantQueue = [];
                return;
            }
        }

        function batchDone(worker: var, result: var) {
            d.inFlight = Math.max(0, d.inFlight - worker.keys.length);
            if (result.outcome === "ok") {
                const done = Logic.parseBatch(result.stdout);
                for (const k of done.ok)
                    d.thumbs.add(k);
                for (const k of done.bad)
                    d.bad.add(k);
                if (done.bad.length > 0)
                    console.info(log, `${done.bad.length} image(s) could not be read; they are left out`);
                d.thumbsVersion += 1;
            } else if (result.outcome !== "cancelled") {
                // A batch that failed as a whole is not retried in a loop:
                // the next scan tries it again.
                console.warn(log, `thumbnails: batch ${result.outcome}`);
            }
            if (d.queue.length === 0 && d.inFlight === 0)
                console.info(log, `thumbnails ready (${d.thumbs.size})`);
        }

        // `variantOnly`: the chosen variant after the palette script (or
        // instead of it, when only the style changes).
        function paletteStep(variantOnly: bool) {
            const image = d.known().find(i => i.path === d.applying);
            if (variantOnly || root.paletteScript === "") {
                d.applyStep = variantOnly && root.paletteScript !== "" ? "variant" : "palette";
                palette.command = Logic.withWallustDir(["sh", "-c", Logic.WALLUST_APPLY_SCRIPT, "sh"]
                    .concat(Logic.wallustApplyArgs(d.applying, root.thumbDir, root.variantDir, image ?? null, d.style)), root.wallustDir);
            } else {
                if (root.pathFile !== "" && d.applyStep !== "palette") {
                    d.applyStep = "pathFile";
                    pathWriter.command = ["sh", "-c", Logic.PATH_FILE_SCRIPT, "sh", d.applying, root.pathFile];
                    if (!pathWriter.run())
                        d.end("wallpaper.error.pathFile");
                    return;
                }
                d.applyStep = "palette";
                palette.command = [root.paletteScript];
            }
            if (!palette.run())
                d.end("wallpaper.error.palette");
        }
    }

    // Whether awww and a thumbnailer exist, once.
    CommandRunner {
        id: tools

        label: "wallpaper tools"
        command: ["sh", "-c", "command -v awww >/dev/null && echo awww; command -v vipsthumbnail >/dev/null || command -v magick >/dev/null && echo thumbs; command -v wallust >/dev/null && echo wallust; true"]
        timeoutMs: 5000
        onFinished: result => {
            const out = result.stdout.split("\n");
            d.awww = out.includes("awww");
            d.thumbnailer = out.includes("thumbs");
            d.wallust = out.includes("wallust");
            console.info(log, `${d.awww ? "ready" : "unavailable: awww is not installed"}${d.thumbnailer ? "" : "; no thumbnailer (vipsthumbnail or magick), images are shown scaled"}`);
            d.startThumbs();
            d.queuePalettes();
        }
    }

    CommandRunner {
        id: scanner

        label: "wallpaper scan"
        timeoutMs: 30000
        maxOutputChars: 8388608
        onFinished: result => {
            if (d.rescan || d.scanned !== root.folder) {
                d.rescan = false;
                root.refresh();
                return;
            }
            if (result.outcome !== "ok") {
                d.scanStatus = result.exitCode === 2 ? "missing" : "error";
                d.setImages([]);
                d.queue = [];
                d.paletteQueue = [];
                return;
            }
            const scan = Logic.parseScan(result.stdout, root.folder);
            const inFlight = new Set(workerA.keys.concat(workerB.keys));
            d.thumbs = scan.thumbs;
            d.bad = scan.bad;
            // Palettes being made now are kept; they arrive with their batch.
            d.palettes = scan.palettes;
            d.paletteBad = new Set(Array.from(scan.paletteBad).filter(k => d.paletteRetried.has(k)));
            for (const k of scan.paletteBad)
                d.paletteRetried.add(k);
            d.variants = scan.variants;
            // As palettes: a failure of an earlier run is tried again once.
            const variantBad = new Map();
            for (const [k, ids] of scan.variantBad) {
                const kept = new Set(Array.from(ids).filter(id => d.variantRetried.has(`${k}.${id}`)));
                if (kept.size > 0)
                    variantBad.set(k, kept);
            }
            d.variantBad = variantBad;
            d.variantsVersion += 1;
            d.truncated = scan.truncated;
            d.stills = scan.stills;
            d.setImages(scan.images);
            d.queue = Logic.missing(scan.images, scan.thumbs, scan.bad).filter(i => !inFlight.has(i.key));
            d.thumbsVersion += 1;
            d.scanStatus = "ready";
            console.info(log, `${scan.images.length} image(s)${scan.truncated ? " (stopped at the limit)" : ""}, ${d.queue.length} thumbnail(s) to make`);
            // Images that are gone or changed. Never after an empty or cut scan,
            // so an unmounted folder does not wipe the cache.
            const stale = (scan.images.length > 0 && !scan.truncated
                ? Logic.staleFiles(scan.images.concat(scan.stills), scan.thumbs, scan.bad, scan.paletteFiles, scan.paletteBad, scan.variantFiles) : []).slice(0, Logic.MAX_PRUNE);
            if (stale.length > 0 && !pruner.running) {
                pruner.command = ["sh", "-c", Logic.PRUNE_SCRIPT, "sh"].concat(Logic.pruneArgs(root.thumbDir, stale));
                pruner.run();
                for (const f of stale) {
                    if (f.startsWith("variants/")) {
                        d.variants.delete(f.slice(9, f.indexOf(".")));
                        continue;
                    }
                    const key = f.slice(0, f.lastIndexOf("."));
                    d.thumbs.delete(key);
                    d.bad.delete(key);
                    d.palettes.delete(key);
                    d.paletteBad.delete(key);
                }
            }
            d.palettesUpdated();
            console.info(log, `${d.palettes.size} palette(s) ready (${root.palettesStatus})`);
            d.startThumbs();
            d.queuePalettes();
        }
    }

    CommandRunner {
        id: workerA

        property var keys: []

        label: "wallpaper thumbnails"
        timeoutMs: 120000
        onFinished: result => {
            d.batchDone(workerA, result);
            workerA.keys = [];
            d.nextBatch(workerA);
        }
    }

    CommandRunner {
        id: workerB

        property var keys: []

        label: "wallpaper thumbnails"
        timeoutMs: 120000
        onFinished: result => {
            d.batchDone(workerB, result);
            workerB.keys = [];
            d.nextBatch(workerB);
        }
    }

    // Wallust palettes, one batch at a time.
    CommandRunner {
        id: paletter

        property var keys: []
        // Making variants (P5-014) rather than palettes.
        property bool variants: false

        label: "wallpaper palettes"
        timeoutMs: 180000
        onFinished: result => {
            d.paletteInFlight = 0;
            if (result.outcome === "ok") {
                const done = Logic.splitPaletteBatch(result.stdout);
                for (const [k, palette] of done.palettes)
                    d.palettes.set(k, palette);
                for (const k of done.bad) {
                    d.paletteBad.add(k);
                    d.paletteRetried.add(k);
                }
                if (done.bad.length > 0)
                    console.info(log, `${done.bad.length} palette(s) could not be made`);
                for (const [k, made] of done.variants) {
                    const ids = d.variants.get(k) ?? new Set();
                    for (const id of made.keys())
                        ids.add(id);
                    d.variants.set(k, ids);
                }
                for (const [k, failed] of done.variantBad) {
                    const ids = d.variantBad.get(k) ?? new Set();
                    for (const id of failed)
                        ids.add(id);
                    d.variantBad.set(k, ids);
                }
                if (paletter.variants)
                    d.variantsVersion += 1;
                else
                    d.palettesUpdated();
            } else if (result.outcome !== "cancelled") {
                // Not retried in a loop: the next scan tries again.
                console.warn(log, `palettes: batch ${result.outcome}`);
                d.paletteQueue = [];
            }
            const wasVariants = paletter.variants;
            paletter.keys = [];
            paletter.variants = false;
            if (!wasVariants && d.paletteQueue.length === 0)
                console.info(log, `palettes ready (${d.palettes.size}), ${d.variantQueue.length} image(s) to make variants of`);
            else if (wasVariants && d.variantQueue.length === 0)
                console.info(log, `variants ready (${d.variants.size} image(s))`);
            d.nextPalettes();
        }
    }

    CommandRunner {
        id: pruner

        label: "wallpaper thumbnail cleanup"
        timeoutMs: 30000
    }

    // The image awww shows now.
    CommandRunner {
        id: querier

        label: "awww query"
        command: d.withCache(["awww", "query"])
        timeoutMs: 5000
        onFinished: result => {
            if (result.outcome === "ok")
                d.current = Logic.currentFrom(result.stdout);
        }
    }

    CommandRunner {
        id: applier

        label: "awww"
        timeoutMs: 20000
        onFinished: result => {
            if (result.outcome !== "ok") {
                d.end(result.exitCode === 3 ? "wallpaper.error.unavailable" : result.exitCode === 4 ? "wallpaper.error.daemon" : "wallpaper.error.failed");
                return;
            }
            d.current = d.applying;
            const image = d.known().find(i => i.path === d.applying);
            const palette = d.style !== "" ? (d.peek?.path === d.applying ? d.peek.palette : undefined)
                : image ? d.palettes.get(image.key) : undefined;
            if (palette !== undefined)
                d.adopt(palette);
            root.wallpaperSet(d.applying);
            d.paletteStep(false);
        }
    }

    CommandRunner {
        id: pathWriter

        label: "wallpaper path file"
        timeoutMs: 5000
        onFinished: result => {
            if (result.outcome !== "ok") {
                d.end("wallpaper.error.pathFile");
                return;
            }
            d.applyStep = "palette";
            d.paletteStep(false);
        }
    }

    // The chosen variant's kept palette, read while awww works, so the theme
    // takes it as it would the wallpaper's own palette.
    CommandRunner {
        id: peeker

        property string path: ""

        label: "wallpaper variant palette"
        timeoutMs: 5000
        onFinished: result => {
            if (result.outcome !== "ok" || peeker.path !== d.applying)
                return;
            let palette;
            try {
                palette = JSON.parse(result.stdout);
            } catch (e) {
                console.warn(log, `variant palette unreadable: ${e}`);
                return;
            }
            d.peek = { path: peeker.path, palette: palette };
            // awww was faster.
            if (d.applyStep !== "awww" && d.applyStep !== "")
                d.adopt(palette);
        }
    }

    CommandRunner {
        id: palette

        label: "wallpaper palette"
        timeoutMs: 60000
        onFinished: result => {
            // The palette script ran; now the chosen variant over it.
            if (result.outcome === "ok" && d.applyStep === "palette" && root.paletteScript !== "" && d.style !== "") {
                d.paletteStep(true);
                return;
            }
            d.end(result.outcome === "ok" ? "" : "wallpaper.error.palette");
            console.info(log, `wallpaper applied, palette ${result.outcome}${d.style === "" ? "" : ` (${d.style})`}`);
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.wallpaper"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "wallpaper"

        function refresh(): string {
            return root.refresh() ? "ok" : root.scanStatus;
        }

        function status(): string {
            return JSON.stringify({
                status: root.status, scan: root.scanStatus, folder: root.folder, images: root.images.length,
                thumbs: d.thumbs.size, invalid: d.bad.size, pending: root.thumbsPending,
                palettes: d.palettes.size, palettesPending: root.palettesPending, palettesStatus: root.palettesStatus,
                variants: Array.from(d.variants.values()).reduce((n, ids) => n + ids.size, 0), variantsPending: root.variantsPending,
                tones: d.swatches.map(s => s.tone),
                truncated: root.truncated, current: root.current, style: root.style, applying: root.applying, error: root.applyError
            });
        }

        function images(query: string): string {
            return JSON.stringify(root.filter(query, "").map(i => i.rel));
        }

        // The images of one colour family ("red", "blue", "grey"...).
        function tone(tone: string): string {
            return JSON.stringify(root.filter("", tone).map(i => i.rel));
        }

        // The Wallust palette made for `path`, or "".
        function palette(path: string): string {
            const image = d.images.find(i => i.path === path);
            const p = image ? d.palettes.get(image.key) : undefined;
            return p === undefined ? "" : JSON.stringify(p);
        }

        function apply(path: string): string {
            const e = root.apply(path);
            return e === "" ? "ok" : e;
        }

        // A random image among those that match `query` ("" for any).
        function random(query: string): string {
            const path = root.randomPath(query, "");
            if (path === "")
                return "wallpaper.error.notFound";
            const e = root.apply(path);
            return e === "" ? "ok" : e;
        }
    }

    // Watches the root folder's images (Qt's file system watcher, no polling).
    FolderListModel {
        id: watch

        folder: root.folder === "" ? "" : `file://${root.folder}`
        nameFilters: Logic.nameFilters()
        showDirs: false
        showHidden: false
        sortField: FolderListModel.Unsorted
        onCountChanged: watchDelay.restart()
    }

    Timer {
        id: watchDelay

        interval: Logic.WATCH_DELAY_MS
        onTriggered: {
            if (watch.status === FolderListModel.Ready) {
                console.debug(log, `wallpaper folder changed (${watch.count} images there), scanning`);
                root.refresh();
            }
        }
    }

    Component.onCompleted: tools.run()
}
