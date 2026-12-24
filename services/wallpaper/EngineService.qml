pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.session
import qs.services.wallpaper
import "engineLogic.js" as Logic
import "wallpaperLogic.js" as Wallpapers

// Animated wallpapers of Wallpaper Engine (COMPONENT_SPECS.md §20.6), drawn by
// linux-wallpaperengine when it is installed, always without sound. The
// library (folder) is found in the installed Steam, or is the one in
// `wallpaper.engine.directory`; it is only read.
//
// The chosen one (`wallpaper.engine.current`, its workshop id) is started
// with mao-shell on every monitor, above awww's image. A capture of it is
// kept as its still image (WallpaperService.stillDir) and applied like any
// wallpaper, underneath: that gives the palette, the lock screen's picture
// and what is seen while the background loads or if it fails. Applying a
// normal image stops it.
//
// It is paused while a window is full screen (linux-wallpaperengine does it
// itself) and while the session is locked.
//
//   - status: "initializing", "ready" or "unavailable" (not installed);
//   - items: [{ engine, name, type, dir, preview, supported, path, key }];
//     filter(query), random(query);
//   - apply(id): "" or a translation key; shown(id) once it is on screen, or
//     `error` (a translation key); current: the id on screen, or "";
//     starting; stop();
//   - refresh() reads the library again.
// Changing the frames per second, the mouse, the depth effect or the monitors
// starts it again, the old one staying until the new one is on screen.
//
// IPC: `qs ipc call animated status|items <query>|apply <id>|stop|refresh`.
Singleton {
    id: root

    readonly property var settings: ConfigService.values.wallpaper?.engine ?? {}
    // Where Steam is looked for (tests give an empty folder, never the user's).
    readonly property string home: Quickshell.env("MAO_SHELL_ENGINE_HOME") || Quickshell.env("HOME") || ""
    // The folder set by hand ("" to find Steam's), and the library in use.
    readonly property string chosen: Wallpapers.expandPath(root.settings.directory ?? "", root.home)
    readonly property string folder: d.folder
    readonly property string status: d.installed === null ? "initializing" : d.installed ? "ready" : "unavailable"
    readonly property var items: d.installed ? Logic.entries(d.items, WallpaperService.stills) : []
    readonly property string current: d.live?.engine ?? ""
    readonly property bool starting: d.next !== null
    readonly property string error: d.error

    signal shown(string id)

    function refresh() {
        if (!d.installed)
            return;
        if (scanner.running) {
            d.rescan = true;
            return;
        }
        scanner.folder = root.chosen;
        scanner.command = ["sh", "-c", Logic.SCAN_SCRIPT, "sh", root.chosen, root.home];
        scanner.run();
    }

    function filter(query: string): var {
        return Wallpapers.filter(root.items, query);
    }

    function random(query: string): var {
        const list = root.filter(query).filter(i => i.supported);
        const now = list.find(i => i.engine === root.current)?.path ?? "";
        return Wallpapers.pickRandom(list, now, Math.random());
    }

    function apply(id: string): string {
        if (root.status !== "ready")
            return "wallpaper.engine.error.unavailable";
        const item = d.items.find(i => i.engine === id);
        if (item === undefined)
            return "wallpaper.error.notFound";
        if (!item.supported)
            return "wallpaper.engine.error.unsupported";
        d.retries = 0;
        d.asked = true;
        d.launch(item);
        return "";
    }

    function stop() {
        d.save("");
        d.halt();
    }

    onChosenChanged: root.refresh()

    // Tests without a compositor name the monitor (MAO_SHELL_ENGINE_SCREEN).
    readonly property var screens: Quickshell.env("MAO_SHELL_ENGINE_SCREEN") ? [Quickshell.env("MAO_SHELL_ENGINE_SCREEN")]
        : Quickshell.screens.map(s => s.name).filter(n => n !== "")
    // What a running background depends on besides itself.
    readonly property string setup: JSON.stringify([root.screens, Logic.fpsOf(root.settings.fps),
        root.settings.mouse ?? true, root.settings.parallax ?? true])
    onSetupChanged: relaunch.restart()

    // Chosen outside this service (a profile, an imported configuration).
    readonly property string saved: root.settings.current ?? ""
    onSavedChanged: {
        if (d.restored && root.saved !== d.wanted)
            d.follow();
    }

    QtObject {
        id: d

        // null until checked.
        property var installed: null
        property string folder: ""
        property var items: []
        property bool rescan: false
        property string error: ""
        // The id wanted on screen ("" for none).
        property string wanted: ""
        // The slot on screen and the one starting.
        property var live: null
        property var next: null
        property bool restored: false
        // The start in progress was asked for (apply), rather than a restore.
        property bool asked: false
        // Stopped to show a normal image that is being applied.
        property bool yielded: false
        // The corrected effects (engineLogic ASSETS_SCRIPT), or "".
        property string assets: ""
        property int retries: 0
        // `setup` at the last start.
        property string setup: ""
        // The still image waiting for WallpaperService to be free.
        property var still: null
        property bool stillAsked: false

        function save(id: string) {
            d.wanted = id;
            if (root.saved === id)
                return;
            const e = ConfigService.set("wallpaper.engine.current", id);
            if (e !== "")
                console.warn(log, `the background was not saved: ${e}`);
        }

        function launch(item: var) {
            retry.stop();
            const screens = root.screens;
            if (screens.length === 0)
                return;
            d.error = "";
            d.yielded = false;
            d.wanted = item.engine;
            d.setup = root.setup;
            const slot = d.live === slotA ? slotB : slotA;
            d.next = slot;
            const capture = `${WallpaperService.stillDir}/.capture-${slot === slotA ? "a" : "b"}.jpg`;
            slot.launch(item, Logic.startCommand(item, screens, Object.assign({}, root.settings, { assets: d.assets }), capture), capture, `${WallpaperService.stillDir}/${item.engine}.jpg`);
            console.info(log, `starting background ${item.engine} (${item.type}) on ${screens.length} monitor(s)`);
        }

        function halt() {
            retry.stop();
            relaunch.stop();
            d.wanted = "";
            d.live = null;
            d.next = null;
            d.still = null;
            slotA.halt();
            slotB.halt();
        }

        // Starts the saved background, or stops when there is none.
        function follow() {
            if (root.saved === "") {
                d.halt();
                return;
            }
            const item = d.items.find(i => i.engine === root.saved && i.supported);
            if (item === undefined) {
                console.warn(log, `the chosen background ${root.saved} is not in the library`);
                return;
            }
            d.asked = false;
            d.launch(item);
        }

        function restore() {
            if (d.restored || ConfigService.status === "initializing" || !d.installed || scanner.running || effectsMaker.running || d.items.length === 0)
                return;
            d.restored = true;
            if (root.saved !== "" && d.wanted === "")
                d.follow();
        }

        function ready(slot: var, still: var) {
            if (slot !== d.next)
                return;
            const old = d.live;
            d.live = slot;
            d.next = null;
            if (old !== null && old !== slot)
                old.halt();
            const id = slot.engine;
            d.save(id);
            steady.restart();
            d.still = still;
            d.stillAsked = d.asked;
            d.applyStill();
            d.asked = false;
            root.shown(id);
        }

        function applyStill() {
            if (d.still === null || WallpaperService.applying)
                return;
            // Brought back at start: its image is usually already awww's,
            // which is known after the first scan.
            if (!d.stillAsked && ["idle", "scanning"].includes(WallpaperService.scanStatus) && WallpaperService.folder !== "")
                return;
            const still = d.still;
            d.still = null;
            if (!d.stillAsked && WallpaperService.current === still.path)
                return;
            const e = WallpaperService.applyStill(still);
            if (e !== "")
                console.warn(log, `the background's still image was not applied: ${e}`);
        }

        function failed(slot: var) {
            if (slot !== d.next)
                return;
            d.next = null;
            d.error = "wallpaper.engine.error.failed";
            // The one before stays.
            if (d.live !== null)
                d.wanted = d.live.engine;
            else if (d.asked && root.saved !== d.wanted)
                d.wanted = "";
            else
                d.again();
            d.asked = false;
        }

        function ended(slot: var) {
            if (slot !== d.live)
                return;
            d.live = null;
            if (d.next === null)
                d.again();
        }

        function again() {
            if (d.retries >= Logic.MAX_RETRIES) {
                d.error = "wallpaper.engine.error.failed";
                console.warn(log, "the background keeps stopping; its still image stays");
                return;
            }
            d.retries += 1;
            retry.restart();
        }
    }

    EngineSlot {
        id: slotA

        paused: LockService.locked
        onReady: still => d.ready(slotA, still)
        onFailed: d.failed(slotA)
        onEnded: d.ended(slotA)
    }

    EngineSlot {
        id: slotB

        paused: LockService.locked
        onReady: still => d.ready(slotB, still)
        onFailed: d.failed(slotB)
        onEnded: d.ended(slotB)
    }

    Timer {
        id: retry

        interval: Logic.RETRY_MS
        onTriggered: d.follow()
    }

    Timer {
        id: steady

        interval: Logic.STEADY_MS
        onTriggered: d.retries = 0
    }

    // Several changes at once (a slider, a monitor coming back) start it once.
    Timer {
        id: relaunch

        interval: 1000
        onTriggered: {
            const item = d.wanted === "" || d.yielded || d.setup === root.setup ? undefined : d.items.find(i => i.engine === d.wanted);
            if (item !== undefined)
                d.launch(item);
        }
    }

    Connections {
        target: WallpaperService

        // It would hide the new image and awww's transition.
        function onApplyStarted(path: string) {
            if (d.wanted === "" || WallpaperService.isStill(path))
                return;
            d.halt();
            d.yielded = true;
        }

        function onWallpaperSet(path: string) {
            if (WallpaperService.isStill(path))
                return;
            d.yielded = false;
            d.save("");
        }

        function onScanStatusChanged() {
            d.applyStill();
        }

        function onApplyingChanged() {
            if (WallpaperService.applying)
                return;
            // The normal image could not be shown: back to the background.
            if (d.yielded) {
                d.yielded = false;
                d.follow();
            }
            d.applyStill();
        }
    }

    Connections {
        target: ConfigService

        function onStatusChanged() {
            d.restore();
        }
    }

    CommandRunner {
        id: tools

        label: "animated wallpaper tools"
        command: ["sh", "-c", `command -v ${Logic.PROGRAM} >/dev/null && command -v setpriv >/dev/null && echo yes; true`]
        timeoutMs: 5000
        onFinished: result => {
            d.installed = result.stdout.trim() === "yes";
            console.info(log, d.installed ? "ready" : `unavailable: ${Logic.PROGRAM} is not installed`);
            root.refresh();
        }
    }

    CommandRunner {
        id: scanner

        property string folder: ""

        label: "animated wallpaper scan"
        timeoutMs: 15000
        maxOutputChars: 8388608
        onFinished: result => {
            if (d.rescan || scanner.folder !== root.chosen) {
                d.rescan = false;
                root.refresh();
                return;
            }
            const scan = Logic.parseScan(result.outcome === "ok" ? result.stdout : "");
            d.folder = scan.folder;
            d.items = scan.items;
            const effects = Logic.assetsOf(d.folder);
            if (effects === "") {
                d.assets = "";
            } else if (!effectsMaker.running) {
                effectsMaker.command = ["sh", "-c", Logic.ASSETS_SCRIPT, "sh", effects, `${WallpaperService.thumbDir}/engine-assets`];
                effectsMaker.run();
            }
            console.info(log, `${d.items.length} background(s)${result.outcome === "ok" ? "" : ` (${result.exitCode === 2 ? "no library" : result.outcome})`}`);
            Qt.callLater(d.restore);
        }
    }

    CommandRunner {
        id: effectsMaker

        label: "animated wallpaper effects"
        timeoutMs: 60000
        onFinished: result => {
            d.assets = result.outcome === "ok" ? result.stdout.trim() : "";
            Qt.callLater(d.restore);
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.engine"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "animated"

        function status(): string {
            return JSON.stringify({ status: root.status, folder: root.folder, items: root.items.length, current: root.current, saved: root.saved,
                starting: root.starting, paused: LockService.locked, error: root.error });
        }

        function items(query: string): string {
            return JSON.stringify(root.filter(query).map(i => ({ id: i.engine, name: i.name, type: i.type, supported: i.supported })));
        }

        function apply(id: string): string {
            const e = root.apply(id);
            return e === "" ? "ok" : e;
        }

        function stop(): string {
            root.stop();
            return "ok";
        }

        function refresh(): string {
            root.refresh();
            return "ok";
        }
    }

    Component.onCompleted: tools.run()
}
