pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import qs.services.theme
import qs.services.wallpaper
import "wallpaperLogic.js" as Logic
import "paletteLogic.js" as PaletteLogic

// Palettes (COMPONENT_SPECS.md §8.3, P5-014): the Wallust variants of the
// current wallpaper's palette. WallpaperService makes the variants of every
// image ahead of time and keeps them (wallpaperLogic VARIANTS; Normal is the
// image's own palette); this service asks it to make the current
// wallpaper's first and reads them.
//
//   - status: "unavailable" (no Wallust, or the wallpaper is not one of the
//     gallery's images), "making" (some still to be made) or "ready";
//   - variants: [{ id, mode, palette }] in VARIANTS order, palette null
//     while not made or when it failed;
//   - variant(id): the palette of one variant, or null;
//   - style: palette.style, the variant applied whenever the wallpaper
//     changes ("" = the user's own Wallust mode, shown as Normal);
//     choose(id) saves it and applies it to the current wallpaper at once
//     ("" or a translation key); the theme takes the variant's palette
//     straight away when it is made;
//   - preview(id) shows a variant without applying it, cancelPreview()
//     returns; choosing also ends the preview;
//   - customs: the user's own palettes (palette.custom, paletteLogic), which
//     choose and preview take as they take variants. create(source, name)
//     copies a variant or a custom palette and names it; rename(id, name),
//     remove(id) (the chosen one goes back to Normal), edit(id, colours)
//     checks the contrast before saving. They return { error, ... }, error
//     "" or a translation key.
//
// IPC: `qs ipc call palettes status`, `choose <id>`, `preview <id>`,
// `cancel`, `customs`, `create <source> <name>`, `rename <id> <name>`,
// `remove <id>`, `edit <id> <colours JSON>`.
Singleton {
    id: root

    readonly property var image: WallpaperService.images.find(i => i.path === WallpaperService.current) ?? null
    readonly property string key: root.image?.key ?? ""
    readonly property bool usable: root.key !== "" && WallpaperService.palettesStatus !== "unavailable"
    // The variants made for the current wallpaper, per WallpaperService.
    readonly property var ids: root.usable ? WallpaperService.variantIds(root.key) : new Set()
    readonly property var normal: root.usable ? WallpaperService.paletteOf(root.key) : null
    readonly property bool complete: root.normal !== null && Logic.VARIANTS.every(v => v.id === "normal" || d.made.has(v.id))
    readonly property string status: !root.usable ? "unavailable"
        : root.complete || (WallpaperService.variantsPending === 0 && WallpaperService.palettesPending === 0 && !reader.running) ? "ready" : "making"
    readonly property var variants: Logic.VARIANTS.map(v => ({
        id: v.id,
        mode: v.mode,
        palette: v.id === "normal" ? root.normal : d.made.get(v.id) ?? null
    }))

    readonly property string style: WallpaperService.style
    readonly property var customs: WallpaperService.customs

    // A variant's or a custom palette's colours, or null.
    function variant(id: string): var {
        const custom = PaletteLogic.findCustom(root.customs, id);
        if (custom !== null)
            return PaletteLogic.colours(custom);
        return root.variants.find(v => v.id === id)?.palette ?? null;
    }

    function choose(id: string): string {
        if (Logic.variantOf(id) === null && PaletteLogic.findCustom(root.customs, id) === null)
            return "palettes.error.unknown";
        const style = PaletteLogic.styleOf(id, root.customs);
        const e = ConfigService.set("palette.style", style);
        if (e !== "") {
            console.warn(log, `palette.style not saved: ${e}`);
            return "palettes.error.notSaved";
        }
        ThemeService.endPreview();
        if (!root.usable)
            return "";
        const palette = root.variant(id);
        if (palette !== null)
            ThemeService.adoptPalette(palette);
        return WallpaperService.applyStyle(style);
    }

    function create(source: string, name: string): var {
        const r = PaletteLogic.create(root.customs, root.variant(source), name);
        if (!r.ok)
            return { error: `palettes.error.${r.error}`, id: "" };
        const e = d.save(r.list);
        return { error: e, id: e === "" ? r.id : "" };
    }

    function rename(id: string, name: string): var {
        const r = PaletteLogic.rename(root.customs, id, name);
        return { error: r.ok ? d.save(r.list) : `palettes.error.${r.error}` };
    }

    function remove(id: string): var {
        const r = PaletteLogic.remove(root.customs, id);
        if (!r.ok)
            return { error: `palettes.error.${r.error}` };
        // The chosen one goes back to Wallust's own.
        if (root.style === id) {
            const e = root.choose("normal");
            if (e !== "" && e !== "wallpaper.error.notFound")
                return { error: e };
        }
        return { error: d.save(r.list) };
    }

    // `colours`: some or all of background, foreground, color0..color15.
    function edit(id: string, colours: var): var {
        const r = PaletteLogic.edit(root.customs, id, colours);
        if (!r.ok)
            return { error: `palettes.error.${r.error}`, problems: r.problems };
        const e = d.save(r.list);
        // The chosen one is applied again with its new colours.
        if (e === "" && root.style === id && root.usable) {
            ThemeService.adoptPalette(root.variant(id));
            WallpaperService.applyStyle(id);
        }
        return { error: e, problems: [] };
    }

    function preview(id: string): bool {
        const palette = root.variant(id);
        return palette !== null && ThemeService.previewPalette(palette);
    }

    function cancelPreview() {
        ThemeService.endPreview();
    }

    onKeyChanged: {
        d.made = new Map();
        d.loadedKey = "";
        if (root.key !== "")
            WallpaperService.prioritize(root.key);
        d.load();
    }
    onIdsChanged: d.load()

    QtObject {
        id: d

        property var made: new Map()

        function save(list: var): string {
            const e = ConfigService.set("palette.custom", list);
            if (e !== "")
                console.warn(log, `palette.custom not saved: ${e}`);
            return e === "" ? "" : "palettes.error.notSaved";
        }
        // The key and number of variants read last.
        property string loadedKey: ""
        property int loadedCount: 0

        function load() {
            if (!root.usable || reader.running)
                return;
            const count = root.ids.size;
            if (count === 0 || (d.loadedKey === root.key && d.loadedCount === count))
                return;
            d.loadedKey = root.key;
            d.loadedCount = count;
            reader.key = root.key;
            reader.command = ["sh", "-c", Logic.VARIANT_READ_SCRIPT, "sh", WallpaperService.variantDir, root.key];
            reader.run();
        }
    }

    CommandRunner {
        id: reader

        property string key: ""

        label: "palette variants"
        timeoutMs: 10000
        onFinished: result => {
            if (reader.key === root.key && result.outcome === "ok")
                d.made = Logic.parseVariants(result.stdout, reader.key).ok;
            // The wallpaper or its variants changed meanwhile.
            d.load();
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
            return JSON.stringify({ status: root.status, key: root.key, style: root.style,
                previewing: ThemeService.previewing, variants: variants });
        }

        function choose(id: string): string {
            const e = root.choose(id);
            return e === "" ? "ok" : e;
        }

        function preview(id: string): string {
            return root.preview(id) ? "ok" : "palettes.error.notMade";
        }

        function cancel(): string {
            root.cancelPreview();
            return "ok";
        }

        function customs(): string {
            return JSON.stringify(root.customs);
        }

        function create(source: string, name: string): string {
            const r = root.create(source, name);
            return r.error === "" ? r.id : r.error;
        }

        function rename(id: string, name: string): string {
            const r = root.rename(id, name);
            return r.error === "" ? "ok" : r.error;
        }

        function remove(id: string): string {
            const r = root.remove(id);
            return r.error === "" ? "ok" : r.error;
        }

        function edit(id: string, colours: string): string {
            let raw;
            try {
                raw = JSON.parse(colours);
            } catch (e) {
                return "palettes.error.palette";
            }
            const r = root.edit(id, raw);
            return r.error === "" ? "ok" : `${r.error} ${JSON.stringify(r.problems)}`;
        }
    }
}
