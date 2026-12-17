pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.wallpaper
import "wallpaperLogic.js" as Logic

// Palettes (COMPONENT_SPECS.md §8.3, P5-014): the Wallust variants of the
// current wallpaper's palette. Wallust makes each one from the same image
// with another of its palette modes (wallpaperLogic VARIANTS: Normal is the
// user's own mode), with the user's Wallust settings and without their
// templates, as the wallpaper palettes are (§20.5). They are made in the
// background when the wallpaper changes and kept in
// <wallpaper cache>/variants as "<key>.<variant>.json" and ".wallust"; only
// the current wallpaper's are kept. A variant that failed is tried again
// once per shell run.
//
//   - status: "unavailable" (no Wallust, or the wallpaper is not one of the
//     gallery's images), "making" or "ready";
//   - variants: [{ id, mode, palette }] in VARIANTS order, palette null
//     while not made or when it failed;
//   - variant(id): the palette of one variant, or null.
//
// IPC: `qs ipc call palettes status`.
Singleton {
    id: root

    readonly property string dir: `${WallpaperService.thumbDir}/variants`
    readonly property var image: WallpaperService.images.find(i => i.path === WallpaperService.current) ?? null
    readonly property string key: root.image?.key ?? ""
    readonly property bool usable: root.key !== "" && WallpaperService.palettesStatus !== "unavailable"
    readonly property string status: !root.usable ? "unavailable" : reader.running || maker.running ? "making" : "ready"
    readonly property var variants: Logic.VARIANTS.map(v => ({
        id: v.id,
        mode: v.mode,
        palette: d.made.get(v.id) ?? null
    }))

    function variant(id: string): var {
        return d.made.get(id) ?? null;
    }

    onKeyChanged: d.load()
    onUsableChanged: d.load()

    QtObject {
        id: d

        // The key the variants below belong to.
        property string loaded: ""
        property var made: new Map()
        property var bad: new Set()
        // "<key>.<id>" already tried again in this shell run.
        property var retried: new Set()

        function load() {
            if (!root.usable) {
                d.loaded = "";
                d.made = new Map();
                return;
            }
            if (d.loaded === root.key)
                return;
            if (reader.running || maker.running) {
                // Picked up when the running one ends.
                return;
            }
            d.loaded = root.key;
            d.made = new Map();
            d.bad = new Set();
            reader.key = root.key;
            reader.command = ["sh", "-c", Logic.VARIANT_READ_SCRIPT, "sh", root.dir, root.key];
            reader.run();
        }

        function make() {
            const ids = Logic.VARIANTS.map(v => v.id).filter(id => !d.made.has(id)
                && (!d.bad.has(id) || !d.retried.has(`${root.key}.${id}`)));
            if (ids.length === 0 || root.image === null)
                return;
            for (const id of ids)
                d.retried.add(`${root.key}.${id}`);
            maker.key = root.key;
            maker.command = ["nice", "-n", "19", "sh", "-c", Logic.PALETTE_SCRIPT, "sh"]
                .concat(Logic.variantArgs(root.dir, WallpaperService.wallustConfig, WallpaperService.wallustTemplate, root.image, ids));
            if (maker.run())
                console.info(log, `making ${ids.length} Wallust variant(s) of the wallpaper's palette`);
        }

        function take(output: string, key: string) {
            const r = Logic.parseVariants(output, key);
            const made = new Map(d.made);
            for (const [id, palette] of r.ok)
                made.set(id, palette);
            for (const id of r.bad)
                d.bad.add(id);
            d.made = made;
        }

        // A wallpaper changed while one ran.
        function stale(key: string): bool {
            if (key === root.key && root.usable)
                return false;
            d.loaded = "";
            d.load();
            return true;
        }
    }

    CommandRunner {
        id: reader

        property string key: ""

        label: "palette variants"
        timeoutMs: 10000
        onFinished: result => {
            if (d.stale(reader.key))
                return;
            if (result.outcome === "ok")
                d.take(result.stdout, reader.key);
            d.make();
        }
    }

    CommandRunner {
        id: maker

        property string key: ""

        label: "palette variants"
        timeoutMs: 180000
        onFinished: result => {
            if (d.stale(maker.key))
                return;
            if (result.outcome === "ok") {
                d.take(result.stdout, maker.key);
                console.info(log, `${d.made.size} of ${Logic.VARIANTS.length} Wallust variant(s) ready`);
            } else if (result.outcome !== "cancelled") {
                // Not retried in a loop: the next wallpaper or run tries again.
                console.warn(log, `variants: ${result.outcome}`);
            }
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.palettes"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "palettes"

        function status(): string {
            const variants = {};
            for (const v of root.variants)
                variants[v.id] = v.palette;
            return JSON.stringify({ status: root.status, key: root.key, variants: variants });
        }
    }
}
