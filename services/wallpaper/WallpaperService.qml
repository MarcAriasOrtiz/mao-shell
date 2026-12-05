pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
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
//     call it when they open; nothing is polled);
//   - images: [{ path, rel, name, key }], sorted; truncated: more than
//     MAX_IMAGES were found;
//   - thumbnails are made in the background, two batches at a time and at a
//     lower priority, and kept in $XDG_CACHE_HOME/mao-shell/wallpapers; a
//     changed original gets a new one, and those of removed or changed
//     images are deleted after a scan. thumbUrl(key) (bind thumbsVersion),
//     invalid(key): the image could not be read; thumbsPending;
//   - current: the image awww shows; apply(path) returns "" or a
//     translation key; applying, applyError.
//
// Paths go to the scripts only as arguments. Tests and nested sessions set
// MAO_SHELL_WALLPAPER_SCRIPT and MAO_SHELL_WALLPAPER_PATH_FILE (fakes that
// override the settings) and MAO_SHELL_AWWW_CACHE (awww's cache directory).
//
// IPC: `qs ipc call wallpaper refresh`, `status`, `images <query>`,
// `apply <path>`.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string folder: Logic.expandPath(ConfigService.values.wallpaper?.directory ?? "", root.home)
    readonly property string thumbDir: `${Quickshell.env("XDG_CACHE_HOME") || `${root.home}/.cache`}/mao-shell/wallpapers`
    readonly property string paletteScript: Quickshell.env("MAO_SHELL_WALLPAPER_SCRIPT")
        || Logic.expandPath(ConfigService.values.wallpaper?.paletteScript ?? "", root.home)
    readonly property string pathFile: Quickshell.env("MAO_SHELL_WALLPAPER_PATH_FILE")
        || Logic.expandPath(ConfigService.values.wallpaper?.pathFile ?? "", root.home)
    readonly property string awwwCache: Quickshell.env("MAO_SHELL_AWWW_CACHE") || ""
    readonly property bool reducedMotion: ConfigService.values.accessibility?.reducedMotion ?? false

    readonly property string status: d.awww === null ? "initializing" : d.awww ? "ready" : "unavailable"
    readonly property string errorString: d.awww === false ? "awww is not installed" : ""
    readonly property string scanStatus: d.scanStatus
    readonly property var images: d.images
    readonly property bool truncated: d.truncated
    readonly property int thumbsVersion: d.thumbsVersion
    readonly property int thumbsPending: d.queue.length + d.inFlight
    readonly property bool thumbnailer: d.thumbnailer
    readonly property string current: d.current
    readonly property bool applying: d.applyStep !== ""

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

    function filter(query: string): var {
        return Logic.filter(d.images, query).filter(i => !d.bad.has(i.key));
    }

    // A random image among those that match `query` (every image for ""),
    // other than the current one when there is another; "" when none.
    function randomPath(query: string): string {
        return Logic.pickRandom(root.filter(query), d.current, Math.random())?.path ?? "";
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
        if (root.status !== "ready")
            return "wallpaper.error.unavailable";
        if (!d.images.some(i => i.path === path) || d.bad.has(d.images.find(i => i.path === path).key))
            return "wallpaper.error.notFound";
        if (d.applyStep !== "")
            return "wallpaper.error.busy";
        d.applyError = "";
        d.applying = path;
        d.applyStep = "awww";
        applier.command = d.withCache(["sh", "-c", Logic.APPLY_SCRIPT, "sh"].concat(Logic.applyArgs(path, root.reducedMotion)));
        if (!applier.run()) {
            d.end("wallpaper.error.failed");
            return "wallpaper.error.failed";
        }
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
        property bool truncated: false
        property var thumbs: new Set()
        property var bad: new Set()
        property int thumbsVersion: 0
        property var queue: []
        property int inFlight: 0
        property string current: ""
        property string applying: ""
        property string applyStep: ""
        property string applyError: ""

        function setImages(list: var) {
            d.images = list;
        }

        // awww reads and writes its cache under XDG_CACHE_HOME.
        function withCache(command: var): var {
            return root.awwwCache === "" ? command : ["env", `XDG_CACHE_HOME=${root.awwwCache}`].concat(command);
        }

        // The apply chain ends: "" when it went well, else a translation key.
        function end(key: string) {
            d.applyError = key;
            d.applyStep = "";
            d.applying = "";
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

        function paletteStep() {
            if (root.paletteScript !== "") {
                if (root.pathFile !== "" && d.applyStep !== "palette") {
                    d.applyStep = "pathFile";
                    pathWriter.command = ["sh", "-c", Logic.PATH_FILE_SCRIPT, "sh", d.applying, root.pathFile];
                    if (!pathWriter.run())
                        d.end("wallpaper.error.pathFile");
                    return;
                }
                d.applyStep = "palette";
                palette.command = [root.paletteScript];
            } else {
                d.applyStep = "palette";
                palette.command = ["wallust", "run", "-s", d.applying];
            }
            if (!palette.run())
                d.end("wallpaper.error.palette");
        }
    }

    // Whether awww and a thumbnailer exist, once.
    CommandRunner {
        id: tools

        label: "wallpaper tools"
        command: ["sh", "-c", "command -v awww >/dev/null && echo awww; command -v vipsthumbnail >/dev/null || command -v magick >/dev/null && echo thumbs; true"]
        timeoutMs: 5000
        onFinished: result => {
            const out = result.stdout.split("\n");
            d.awww = out.includes("awww");
            d.thumbnailer = out.includes("thumbs");
            console.info(log, `${d.awww ? "ready" : "unavailable: awww is not installed"}${d.thumbnailer ? "" : "; no thumbnailer (vipsthumbnail or magick), images are shown scaled"}`);
            d.startThumbs();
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
                return;
            }
            const scan = Logic.parseScan(result.stdout, root.folder);
            const inFlight = new Set(workerA.keys.concat(workerB.keys));
            d.thumbs = scan.thumbs;
            d.bad = scan.bad;
            d.truncated = scan.truncated;
            d.setImages(scan.images);
            d.queue = Logic.missing(scan.images, scan.thumbs, scan.bad).filter(i => !inFlight.has(i.key));
            d.thumbsVersion += 1;
            d.scanStatus = "ready";
            console.info(log, `${scan.images.length} image(s)${scan.truncated ? " (stopped at the limit)" : ""}, ${d.queue.length} thumbnail(s) to make`);
            // Images that are gone or changed. Never after an empty or cut scan,
            // so an unmounted folder does not wipe the cache.
            const stale = scan.images.length > 0 && !scan.truncated ? Logic.staleFiles(scan.images, scan.thumbs, scan.bad) : [];
            if (stale.length > 0 && !pruner.running) {
                pruner.command = ["sh", "-c", Logic.PRUNE_SCRIPT, "sh", root.thumbDir].concat(stale);
                pruner.run();
                for (const f of stale) {
                    d.thumbs.delete(f.slice(0, -4));
                    d.bad.delete(f.slice(0, -4));
                }
            }
            d.startThumbs();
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
            root.wallpaperSet(d.applying);
            d.paletteStep();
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
            d.paletteStep();
        }
    }

    CommandRunner {
        id: palette

        label: "wallpaper palette"
        timeoutMs: 60000
        onFinished: result => {
            d.end(result.outcome === "ok" ? "" : "wallpaper.error.palette");
            console.info(log, `wallpaper applied, palette ${result.outcome}`);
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
                truncated: root.truncated, current: root.current, applying: root.applying, error: root.applyError
            });
        }

        function images(query: string): string {
            return JSON.stringify(root.filter(query).map(i => i.rel));
        }

        function apply(path: string): string {
            const e = root.apply(path);
            return e === "" ? "ok" : e;
        }

        // A random image among those that match `query` ("" for any).
        function random(query: string): string {
            const path = root.randomPath(query);
            if (path === "")
                return "wallpaper.error.notFound";
            const e = root.apply(path);
            return e === "" ? "ok" : e;
        }
    }

    Component.onCompleted: tools.run()
}
