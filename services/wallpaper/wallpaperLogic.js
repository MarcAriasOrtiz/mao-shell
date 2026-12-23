.pragma library

// Wallpaper selector (COMPONENT_SPECS.md §20). Pure, so it can be unit tested:
// the fixed scripts WallpaperService runs, reading their output, the
// thumbnail plan and the search. Paths are data: they reach the scripts only
// as arguments, never inside a command line.

const EXTENSIONS = ["jpg", "jpeg", "png", "gif", "webp", "bmp", "tif", "tiff"];
// Wait (ms) after the folder changes before scanning it again, so a batch of
// copied or downloaded images is scanned once.
const WATCH_DELAY_MS = 3000;

// Name filters (both cases) for a folder watch of the images.
function nameFilters() {
    return EXTENSIONS.map(e => `*.${e}`).concat(EXTENSIONS.map(e => `*.${e.toUpperCase()}`));
}
// Most images listed from one root, and the thumbnails made per batch.
const MAX_IMAGES = 20000;
const BATCH = 12;
// Thumbnails fit in this box (pixels), JPEG quality.
const THUMB_SIZE = 400;
const THUMB_QUALITY = 82;
const MAX_QUERY = 128;
// awww's transition, as in the user's own wallpaper script.
const TRANSITION = { type: "any", duration: "2", fps: "60", bezier: ".43,1.19,1,.4" };

// Lists the images below $1 (following links, loops skipped) and then the
// thumbnails and palettes in $2. Records end in NUL:
//   "w<device>-<inode>\t<size>\t<mtime>\t<path>" for each image ("l" instead
//   of "w" when the path itself is a link),
//   "t<file name>" for each thumbnail (".jpg") or failure mark (".bad" for
//   the thumbnail, ".pbad" for the palette),
//   "p<file name>\t<contents>" for each Wallust palette ("<key>.json"),
//   "v<file name>" for each Wallust variant in $2/variants
//   ("<key>.<variant>.json", or ".pbad" when it failed; P5-014).
//   "s" and the fields of "w" for each still image of an animated wallpaper
//   in $2/stills (EngineService), whose reduced copies are in small/.
// $3 is MAX_IMAGES. The extension tests come after it, from EXTENSIONS.
// Exit 2: the root is not a directory.
const SCAN_SCRIPT = 'root=$1; thumbs=$2; max=$3; shift 3; [ -d "$root" ] || exit 2; '
    + 'find -L "$root" -type f \\( "$@" \\) \\( -xtype l -printf "l%D-%i\\t%s\\t%T@\\t%p\\0" -o -printf "w%D-%i\\t%s\\t%T@\\t%p\\0" \\) 2>/dev/null | head -z -n "$max"; '
    + 'if [ -d "$thumbs" ]; then find "$thumbs" -maxdepth 1 -type f \\( -name "*.jpg" -o -name "*.bad" -o -name "*.pbad" \\) -printf "t%f\\0" 2>/dev/null; '
    + 'for f in "$thumbs"/*.json; do [ -f "$f" ] || continue; printf "p%s\\t" "${f##*/}"; head -c 4096 "$f" | tr -d "\\n\\000"; printf "\\0"; done; '
    + 'if [ -d "$thumbs/variants" ]; then find "$thumbs/variants" -maxdepth 1 -type f \\( -name "*.json" -o -name "*.pbad" \\) -printf "v%f\\0" 2>/dev/null; fi; '
    + 'if [ -d "$thumbs/stills" ]; then find "$thumbs/stills" -maxdepth 1 -type f -name "[!.]*.jpg" -printf "s%D-%i\\t%s\\t%T@\\t%p\\0" 2>/dev/null; fi; fi; true';

// Makes thumbnails: $1 the thumbnail directory, $2 the box size, $3 the JPEG
// quality, then pairs of <image path> <key>. Each image is read through a
// link with a fixed name, so characters in its name are never options of the
// thumbnailer. vipsthumbnail when installed, else ImageMagick. Prints
// "ok <key>" or "bad <key>" per image; a failure leaves "<key>.bad", so an
// invalid image is not tried again until it changes.
const THUMB_SCRIPT = 'dir=$1; size=$2; q=$3; shift 3; umask 077; mkdir -p "$dir" || exit 1; '
    + 'link="$dir/.source-$$"; out="$dir/.thumb-$$.jpg"; '
    + 'if command -v vipsthumbnail >/dev/null 2>&1; then tool=vips; elif command -v magick >/dev/null 2>&1; then tool=magick; else exit 3; fi; '
    + 'while [ $# -ge 2 ]; do src=$1; key=$2; shift 2; rm -f "$out"; ln -sfn "$src" "$link" || continue; '
    + 'if [ $tool = vips ]; then vipsthumbnail "$link" -s "${size}x${size}" -o "$out[Q=$q,strip]" >/dev/null 2>&1; '
    + 'else magick "$link[0]" -thumbnail "${size}x${size}" -quality "$q" -strip "$out" >/dev/null 2>&1; fi; '
    + 'if [ -s "$out" ] && mv -f "$out" "$dir/$key.jpg"; then rm -f "$dir/$key.bad"; echo "ok $key"; '
    + 'else : > "$dir/$key.bad"; echo "bad $key"; fi; done; rm -f "$link" "$out"';

// Removes from $1 the files named in $2, $3..., one per line in each (names
// from staleFiles: keys and fixed extensions only). Several names per
// argument, so many files fit the command limits (pruneArgs).
const PRUNE_SCRIPT = 'cd "$1" 2>/dev/null || exit 0; shift; printf "%s\\n" "$@" | grep -E "^(variants/)?[0-9_-]+(\\.[a-z]+)?\\.(jpg|bad|json|wallust|pbad)$" | xargs -r rm -f --';
// Most file names removed per scan (the rest go with the next ones), and
// names per argument (CommandRunner takes 64 arguments of 4096 characters).
const MAX_PRUNE = 2000;
const PRUNE_CHUNK = 64;

// Wallust palettes made ahead of time, so the selector can show them and the
// theme can follow at once. $1 the thumbnail directory, $2 the user's
// wallust.toml (its settings, without its templates, are used, so the palette
// is the one the user's own run makes), $3 the mao-shell template, then pairs
// of triples <image path> <name> <mode>: the palette is kept as
// "<name>.json" and "<name>.wallust", made with Wallust's palette mode
// <mode> ("" for the user's own; P5-014 variants). Each run has a configuration of its own with only
// the mao-shell template, no terminal sequences and no hooks; the image is
// read through a link with a fixed name. Wallust's cache keeps 20 to 120 MB
// per image, so each image gets a temporary one, deleted after it (user
// decision, 2026-12-06); only Wallust's final palette is kept, as
// "<key>.wallust" (about 450 bytes), which `wallust cs` applies at once.
// Prints "pal <name> <palette JSON on one line>" or "nopal <name>" per image;
// a failure leaves "<name>.pbad". Exit 3: Wallust is not installed.
const PALETTE_SCRIPT = 'dir=$1; conf=$2; tpl=$3; shift 3; umask 077; command -v wallust >/dev/null 2>&1 || exit 3; '
    + 'cfg="${dir:?}/.wallust-$$"; trap \'rm -rf "${cfg:?}"\' EXIT; mkdir -p "$cfg/templates" || exit 1; '
    + '{ if [ -r "$conf" ]; then sed "/^[[:space:]]*\\[/,\\$d" "$conf"; fi; printf "\\n[templates]\\nmao-shell.template = \\"mao-shell.json\\"\\nmao-shell.target = \\"%s/out.json\\"\\n" "$cfg"; } > "$cfg/wallust.toml" || exit 1; '
    + 'cp "$tpl" "$cfg/templates/mao-shell.json" || exit 1; link="$cfg/source"; '
    + 'while [ $# -ge 3 ]; do src=$1; key=$2; mode=$3; shift 3; rm -f "${cfg:?}/out.json"; ln -sfn "$src" "$link" || continue; '
    + 'if [ -n "$mode" ]; then XDG_CACHE_HOME="$cfg/cache" wallust -d "$cfg" run -s -q --no-hooks -p "$mode" "$link" >/dev/null 2>&1; '
    + 'else XDG_CACHE_HOME="$cfg/cache" wallust -d "$cfg" run -s -q --no-hooks "$link" >/dev/null 2>&1; fi; '
    + 'w=$(find "$cfg/cache" -type f -name "*_*_*_*" 2>/dev/null | head -n 1); '
    + 'if [ -s "$cfg/out.json" ] && [ -s "$w" ] && cp -f "$w" "$dir/$key.wallust" && mv -f "$cfg/out.json" "$dir/$key.json"; then rm -f "${dir:?}/${key:?}.pbad"; printf "pal %s " "$key"; tr -d "\\n" < "$dir/$key.json"; echo; '
    + 'else rm -f "${dir:?}/${key:?}.wallust"; : > "$dir/$key.pbad"; echo "nopal $key"; fi; rm -rf "${cfg:?}/cache"; done';

// Every image's palette is made ahead of time, however many there are (user
// decision, 2026-12-17: kept so that changing the wallpaper is instant).
const PALETTE_BATCH = 4;

// Applies $1 to every monitor with awww, starting awww-daemon first when it
// is not running (as the user's own script does). $2..$5: transition type,
// duration, fps and bezier. Exit 3: awww is not installed; 4: the daemon did
// not start.
const APPLY_SCRIPT = 'command -v awww >/dev/null 2>&1 || exit 3; '
    + 'if ! awww query >/dev/null 2>&1; then command -v awww-daemon >/dev/null 2>&1 || exit 3; '
    + '(setsid awww-daemon >/dev/null 2>&1 &); i=0; until awww query >/dev/null 2>&1; do i=$((i+1)); [ $i -ge 50 ] && exit 4; sleep 0.1; done; fi; '
    + 'awww img --transition-type "$2" --transition-duration "$3" --transition-fps "$4" --transition-bezier "$5" "$1"';

// The palette step without a palette script, or the chosen variant after
// it (P5-014): Wallust's palette kept for the image ($2, "<key>.wallust" or
// "variants/<key>.<variant>.wallust") through `wallust cs`, at once; without
// one, `wallust run` on the image ($1), in the variant's mode ($3) when one
// is chosen.
// MAO_WALLUST_DIR, when set (nested sessions), is Wallust's configuration
// directory instead of the user's.
const WALLUST_APPLY_SCRIPT = 'if [ -s "$2" ]; then exec wallust ${MAO_WALLUST_DIR:+-d "$MAO_WALLUST_DIR"} cs -f wallust -s -q "$2"; fi; '
    + 'if [ -n "$3" ]; then exec wallust ${MAO_WALLUST_DIR:+-d "$MAO_WALLUST_DIR"} run -s -p "$3" "$1"; fi; '
    + 'exec wallust ${MAO_WALLUST_DIR:+-d "$MAO_WALLUST_DIR"} run -s "$1"';

// A Wallust apply command run with Wallust's configuration in `dir` and its
// cache below it, or unchanged for "" (the user's own Wallust).
function withWallustDir(command, dir) {
    return dir === "" ? command : ["env", `MAO_WALLUST_DIR=${dir}`, `XDG_CACHE_HOME=${dir}/cache`].concat(command);
}

// Writes $1 to the file $2 (the path the user's palette script reads),
// replacing it at once.
const PATH_FILE_SCRIPT = 'printf "%s\\n" "$1" > "$2.mao-shell-tmp" && mv -f "$2.mao-shell-tmp" "$2"';

// find's extension tests for SCAN_SCRIPT: -iname "*.jpg" -o -iname ...
function extensionArgs() {
    const out = [];
    for (const ext of EXTENSIONS) {
        if (out.length > 0)
            out.push("-o");
        out.push("-iname", `*.${ext}`);
    }
    return out;
}

// "~" and "~/..." against `home`. Returns "" for anything that is not an
// absolute path afterwards, or has control characters.
function expandPath(path, home) {
    let p = String(path ?? "").trim();
    if (p === "~")
        p = String(home ?? "");
    else if (p.startsWith("~/"))
        p = `${String(home ?? "").replace(/\/+$/, "")}/${p.slice(2)}`;
    // eslint-disable-next-line no-control-regex
    if (!p.startsWith("/") || /[\u0000-\u001f\u007f]/.test(p))
        return "";
    return p.length > 1 ? p.replace(/\/+$/, "") : p;
}

// The reduced copy of an animated wallpaper's still image, for Wallust: a
// noisy 3440x1440 capture takes it 11 s, the copy half a second.
function smallPath(path) {
    const cut = path.lastIndexOf("/");
    return `${path.slice(0, cut)}/small${path.slice(cut)}`;
}

function validKey(key) {
    return /^\d+-\d+-\d+-\d+(_\d+)?$/.test(String(key ?? ""));
}

// The thumbnail key of an image: device, inode, size and modification time,
// so a changed original gets a new thumbnail.
function keyOf(id, size, mtime) {
    return `${id}-${size}-${String(mtime).replace(".", "_")}`;
}

// File name without folders and extension.
function displayName(path) {
    const name = String(path).slice(String(path).lastIndexOf("/") + 1);
    const dot = name.lastIndexOf(".");
    return dot > 0 ? name.slice(0, dot) : name;
}

// Compares names as people read them: case and accents ignored, numbers by
// value ("a 2" before "a 10").
function naturalCompare(a, b) {
    const split = text => normalize(text).match(/\d+|\D+/g) ?? [];
    const x = split(a);
    const y = split(b);
    for (let i = 0; i < Math.min(x.length, y.length); i++) {
        if (x[i] === y[i])
            continue;
        const nx = /^\d/.test(x[i]);
        const ny = /^\d/.test(y[i]);
        if (nx && ny && Number(x[i]) !== Number(y[i]))
            return Number(x[i]) - Number(y[i]);
        return x[i] < y[i] ? -1 : 1;
    }
    return x.length - y.length;
}

// SCAN_SCRIPT's output below `root` as { images, thumbs, bad, truncated }:
// images [{ path, rel, name, key }] once each (a link and its target, or two
// links to one file, are one image), sorted by folder and name; thumbs and
// bad are the keys that have a thumbnail or a failure mark; stills
// [{ path, rel, name, key, source }] are the animated wallpapers' images,
// `source` being what Wallust reads.
function parseScan(output, root) {
    const prefix = String(root).endsWith("/") ? String(root) : `${root}/`;
    const seen = new Map();
    const images = [];
    const thumbs = new Set();
    const bad = new Set();
    const palettes = new Map();
    const paletteFiles = new Set();
    const paletteBad = new Set();
    const variants = new Map();
    const variantBad = new Map();
    const variantFiles = [];
    const stills = [];
    let listed = 0;
    for (const record of String(output ?? "").split("\u0000")) {
        if (record.startsWith("v")) {
            const file = record.slice(1);
            const m = /^(\d+-\d+-\d+-\d+(?:_\d+)?)\.([a-z]+)\.(json|pbad)$/.exec(file);
            if (!m || variantOf(m[2]) === null)
                continue;
            variantFiles.push({ key: m[1], file: file });
            const into = m[3] === "json" ? variants : variantBad;
            if (!into.has(m[1]))
                into.set(m[1], new Set());
            into.get(m[1]).add(m[2]);
            continue;
        }
        if (record.startsWith("p")) {
            const tab = record.indexOf("\t");
            const name = tab > 0 ? record.slice(1, tab) : "";
            const key = name.slice(0, -5);
            if (!name.endsWith(".json") || !validKey(key))
                continue;
            paletteFiles.add(key);
            const palette = parsePalette(record.slice(tab + 1));
            if (palette !== null)
                palettes.set(key, palette);
            continue;
        }
        if (record.startsWith("t")) {
            const name = record.slice(1);
            const dot = name.lastIndexOf(".");
            const key = name.slice(0, dot);
            if (!validKey(key))
                continue;
            if (name.endsWith(".jpg"))
                thumbs.add(key);
            else if (name.endsWith(".pbad"))
                paletteBad.add(key);
            else if (name.endsWith(".bad"))
                bad.add(key);
            continue;
        }
        if (record.startsWith("s")) {
            const m = /^s(\d+-\d+)\t(\d+)\t(\d+(?:\.\d+)?)\t(\/[^\t]*)$/.exec(record);
            if (m) {
                const name = displayName(m[4]);
                stills.push({ path: m[4], rel: name, name: name, key: keyOf(m[1], m[2], m[3]), source: smallPath(m[4]) });
            }
            continue;
        }
        if (!record.startsWith("w") && !record.startsWith("l"))
            continue;
        const link = record.startsWith("l");
        listed += 1;
        const parts = record.slice(1).split("\t");
        if (parts.length < 4)
            continue;
        const id = parts[0];
        const size = parts[1];
        const mtime = parts[2];
        const path = parts.slice(3).join("\t");
        if (!/^\d+-\d+$/.test(id) || !/^\d+$/.test(size) || !/^\d+(\.\d+)?$/.test(mtime) || !path.startsWith(prefix))
            continue;
        if (size === "0")
            continue;
        const rel = path.slice(prefix.length);
        const image = { path: path, rel: rel, name: displayName(rel), key: keyOf(id, size, mtime) };
        // One entry per file: the file itself rather than a link to it.
        const known = seen.get(id);
        if (known === undefined) {
            seen.set(id, { index: images.length, link: link });
            images.push(image);
        } else if (known.link && !link) {
            images[known.index] = image;
            known.link = false;
        }
    }
    images.sort((a, b) => naturalCompare(a.rel, b.rel));
    return { images: images, thumbs: thumbs, bad: bad, palettes: palettes, paletteFiles: paletteFiles, paletteBad: paletteBad,
        variants: variants, variantBad: variantBad, variantFiles: variantFiles, stills: stills, truncated: listed >= MAX_IMAGES };
}

// Images that need a thumbnail: neither made nor failed before.
function missing(images, thumbs, bad) {
    return images.filter(i => !thumbs.has(i.key) && !bad.has(i.key));
}

// Thumbnail, palette and mark file names of images that are gone or
// changed: keys in `thumbs`, `bad`, `paletteFiles` (every "<key>.json",
// valid or not), `paletteBad` or `variantFiles` ({ key, file } in
// "variants/") that no image has any more.
function staleFiles(images, thumbs, bad, paletteFiles, paletteBad, variantFiles) {
    const keys = new Set(images.map(i => i.key));
    const out = [];
    for (const v of (variantFiles ?? []))
        if (!keys.has(v.key))
            out.push(`variants/${v.file}`, ...(v.file.endsWith(".json") ? [`variants/${v.file.slice(0, -5)}.wallust`] : []));
    for (const k of (paletteFiles ?? []))
        if (!keys.has(k))
            out.push(`${k}.json`, `${k}.wallust`);
    for (const k of (paletteBad ?? []))
        if (!keys.has(k))
            out.push(`${k}.pbad`);
    for (const k of thumbs)
        if (!keys.has(k))
            out.push(`${k}.jpg`);
    for (const k of bad)
        if (!keys.has(k))
            out.push(`${k}.bad`);
    return out;
}

// PRUNE_SCRIPT's arguments: the directory, then the names in chunks.
function pruneArgs(dir, names) {
    const args = [dir];
    for (let i = 0; i < names.length; i += PRUNE_CHUNK)
        args.push(names.slice(i, i + PRUNE_CHUNK).join("\n"));
    return args;
}

// THUMB_SCRIPT's arguments for a batch of images.
function batchArgs(dir, images) {
    const args = [dir, String(THUMB_SIZE), String(THUMB_QUALITY)];
    for (const i of images)
        args.push(i.path, i.key);
    return args;
}

// THUMB_SCRIPT's output: { ok: [keys], bad: [keys] }.
function parseBatch(output) {
    const out = { ok: [], bad: [] };
    for (const line of String(output ?? "").split("\n")) {
        const m = /^(ok|bad) (\S+)$/.exec(line.trim());
        if (m && validKey(m[2]))
            out[m[1]].push(m[2]);
    }
    return out;
}

// Lower case without accents, for comparison.
function normalize(text) {
    return String(text ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}

// Images whose path below the root has every word of the query.
function filter(images, query) {
    const words = normalize(String(query ?? "").slice(0, MAX_QUERY)).split(/\s+/).filter(w => w !== "");
    if (words.length === 0)
        return images;
    return images.filter(i => {
        const text = normalize(i.rel);
        return words.every(w => text.includes(w));
    });
}

// The image awww shows, from `awww query`: the path of the first monitor
// that shows an image, or "".
function currentFrom(output) {
    for (const line of String(output ?? "").split("\n")) {
        const m = /currently displaying: image: (\/.*)$/.exec(line);
        if (m)
            return m[1];
    }
    return "";
}

// A random image of `images` for the "random" choice, other than `current`
// when there is another one; null when there is none. `r` is in [0, 1).
function pickRandom(images, current, r) {
    const list = images.length > 1 ? images.filter(i => i.path !== current) : images;
    if (list.length === 0)
        return null;
    return list[Math.min(list.length - 1, Math.floor(Number(r) * list.length))];
}

// APPLY_SCRIPT's arguments for `path`; no transition with reduced motion.
function applyArgs(path, reducedMotion) {
    return reducedMotion ? [path, "none", "0", TRANSITION.fps, TRANSITION.bezier]
        : [path, TRANSITION.type, TRANSITION.duration, TRANSITION.fps, TRANSITION.bezier];
}

// --- Palettes and tones ------------------------------------------------------

const PALETTE_KEYS = ["background", "foreground", "color0", "color1", "color2", "color3", "color4", "color5",
    "color6", "color7", "color8", "color9", "color10", "color11", "color12", "color13", "color14", "color15"];
// Accent colours of a Wallust dark palette: color1-6 and their lighter 9-14.
const ACCENTS = ["color1", "color2", "color3", "color4", "color5", "color6",
    "color9", "color10", "color11", "color12", "color13", "color14"];
// The colour families of the selector's filter, in the order shown.
const TONES = ["red", "orange", "yellow", "green", "cyan", "blue", "purple", "pink", "grey"];
// An image has a tone when this many of its accents belong to it.
const TONE_MIN = 3;

// A palette from the mao-shell template's JSON: { background, foreground,
// color0..color15 } as "#RRGGBB" (upper case), or null when anything is
// missing or not a colour.
function parsePalette(text) {
    let data;
    try {
        data = JSON.parse(String(text ?? ""));
    } catch (e) {
        return null;
    }
    if (data === null || typeof data !== "object")
        return null;
    const out = {};
    for (const k of PALETTE_KEYS) {
        const v = data[k];
        if (typeof v !== "string" || !/^#[0-9a-fA-F]{6}$/.test(v))
            return null;
        out[k] = v.toUpperCase();
    }
    return out;
}

// PALETTE_SCRIPT's arguments for a batch of images, made with Wallust's
// palette mode `mode` ("" or left out: the user's own).
function paletteArgs(dir, userConfig, template, images, mode) {
    const args = [dir, userConfig, template];
    for (const i of images)
        args.push(i.source ?? i.path, i.key, validMode(mode) ? mode : "");
    return args;
}

// A key, or a key and a variant ("<key>.<variant>"): the names of the
// palette files.
function validName(name) {
    return /^\d+-\d+-\d+-\d+(_\d+)?(\.[a-z]+)?$/.test(String(name ?? ""));
}

// --- Variants (P5-014) -------------------------------------------------------

// The Wallust variants of one image's palette, in the order shown: the same
// image with another of Wallust's palette modes ("" is the user's own mode).
// The names are translation keys ("palette.variant.<id>").
const VARIANTS = [
    { id: "normal", mode: "" },
    { id: "complementary", mode: "darkcomp16" },
    { id: "intense", mode: "harddark16" },
    { id: "soft", mode: "softdark16" },
    { id: "sober", mode: "saliencedarkbalanced16" },
    { id: "light", mode: "light16" }
];

function validMode(mode) {
    return typeof mode === "string" && /^[a-z0-9]+$/.test(mode);
}

function variantOf(id) {
    return VARIANTS.find(v => v.id === id) ?? null;
}

// palette.style (P5-014): the variant applied whenever the wallpaper
// changes. "" (the default, also "normal" and anything unknown) is the
// user's own Wallust mode.
function styleOf(value) {
    const v = variantOf(value);
    return v === null || v.id === "normal" ? "" : v.id;
}

// WALLUST_APPLY_SCRIPT's arguments for `image` ({ path, key }, or null) in
// `style`: [path, kept Wallust file or "", Wallust mode or ""].
function wallustApplyArgs(path, thumbDir, variantDir, image, style) {
    const id = styleOf(style);
    path = image?.source ?? path;
    if (id === "")
        return [path, image ? `${thumbDir}/${image.key}.wallust` : "", ""];
    return [path, image ? `${variantDir}/${image.key}.${id}.wallust` : "", variantOf(id).mode];
}

// Reads the variants kept for one image: $1 the variants directory, $2 the
// image's key. Prints "pal <key>.<id> <palette JSON>" for each made.
const VARIANT_READ_SCRIPT = 'cd "${1:?}" 2>/dev/null || exit 0; key=$2; '
    + 'for f in "$key".*.json; do [ -s "$f" ] || continue; printf "pal %s " "${f%.json}"; tr -d "\\n" < "$f"; echo; done; true';

// The variants `image` still needs (Normal is its wallpaper palette, made
// apart): neither made (`made`, a Set of ids or undefined) nor failed
// (`failed`), unless a failure is to be tried again (`retry(id)`).
function missingVariants(made, failed, retry) {
    return VARIANTS.filter(v => v.id !== "normal" && !(made?.has(v.id))
        && (!(failed?.has(v.id)) || retry(v.id))).map(v => v.id);
}

// Splits a palette batch: wallpaper palettes ("<key>") and variants
// ("<key>.<id>"): { palettes: Map key -> palette, bad: [keys],
// variants: Map key -> Map id -> palette, variantBad: Map key -> [ids] }.
function splitPaletteBatch(output) {
    const batch = parsePaletteBatch(output);
    const out = { palettes: new Map(), bad: [], variants: new Map(), variantBad: new Map() };
    const split = name => {
        const dot = name.indexOf(".");
        return dot < 0 ? null : { key: name.slice(0, dot), id: name.slice(dot + 1) };
    };
    for (const [name, palette] of batch.ok) {
        const v = split(name);
        if (v === null)
            out.palettes.set(name, palette);
        else if (variantOf(v.id) !== null) {
            if (!out.variants.has(v.key))
                out.variants.set(v.key, new Map());
            out.variants.get(v.key).set(v.id, palette);
        }
    }
    for (const name of batch.bad) {
        const v = split(name);
        if (v === null)
            out.bad.push(name);
        else if (variantOf(v.id) !== null) {
            if (!out.variantBad.has(v.key))
                out.variantBad.set(v.key, []);
            out.variantBad.get(v.key).push(v.id);
        }
    }
    return out;
}

// PALETTE_SCRIPT's arguments for the variants `ids` of `image`.
function variantArgs(dir, userConfig, template, image, ids) {
    const args = [dir, userConfig, template];
    for (const id of ids) {
        const v = variantOf(id);
        if (v !== null)
            args.push(image.source ?? image.path, `${image.key}.${v.id}`, v.mode);
    }
    return args;
}

// The variants of `key` in a palette batch (PALETTE_SCRIPT or
// VARIANT_READ_SCRIPT): { ok: Map id -> palette, bad: [ids] }.
function parseVariants(output, key) {
    const batch = parsePaletteBatch(output);
    const out = { ok: new Map(), bad: [] };
    const idOf = name => name.startsWith(`${key}.`) ? name.slice(key.length + 1) : "";
    for (const [name, palette] of batch.ok) {
        const id = idOf(name);
        if (variantOf(id) !== null)
            out.ok.set(id, palette);
    }
    for (const name of batch.bad) {
        const id = idOf(name);
        if (variantOf(id) !== null && !out.ok.has(id))
            out.bad.push(id);
    }
    return out;
}

// PALETTE_SCRIPT's output: { ok: Map key -> palette, bad: [keys] }.
function parsePaletteBatch(output) {
    const out = { ok: new Map(), bad: [] };
    for (const raw of String(output ?? "").split("\n")) {
        const line = raw.trim();
        const m = /^pal (\S+) (.*)$/.exec(line);
        if (m && validName(m[1])) {
            const palette = parsePalette(m[2]);
            if (palette !== null)
                out.ok.set(m[1], palette);
            else
                out.bad.push(m[1]);
            continue;
        }
        const n = /^nopal (\S+)$/.exec(line);
        if (n && validName(n[1]))
            out.bad.push(n[1]);
    }
    return out;
}

// Whether a folder can hold the generated Wallust configuration: its path
// goes inside a TOML string.
function paletteDirOk(dir) {
    // eslint-disable-next-line no-control-regex
    return String(dir ?? "").startsWith("/") && !/["\\\u0000-\u001f\u007f]/.test(String(dir));
}

// { h (0-360), s, l (0-1) } of "#RRGGBB".
function hsl(hex) {
    const n = parseInt(String(hex).slice(1), 16);
    const r = (n >> 16 & 255) / 255;
    const g = (n >> 8 & 255) / 255;
    const b = (n & 255) / 255;
    const max = Math.max(r, g, b);
    const min = Math.min(r, g, b);
    const l = (max + min) / 2;
    const d = max - min;
    if (d === 0)
        return { h: 0, s: 0, l: l };
    const s = d / (1 - Math.abs(2 * l - 1));
    let h;
    if (max === r)
        h = ((g - b) / d) % 6;
    else if (max === g)
        h = (b - r) / d + 2;
    else
        h = (r - g) / d + 4;
    return { h: (h * 60 + 360) % 360, s: s, l: l };
}

// The colour family of "#RRGGBB": greys are the unsaturated, very dark and
// very light colours.
function toneOf(hex) {
    const c = hsl(hex);
    if (c.s < 0.2 || c.l < 0.1 || c.l > 0.92)
        return "grey";
    if (c.h < 15 || c.h >= 345)
        return "red";
    if (c.h < 40)
        return "orange";
    if (c.h < 65)
        return "yellow";
    if (c.h < 165)
        return "green";
    if (c.h < 195)
        return "cyan";
    if (c.h < 255)
        return "blue";
    if (c.h < 290)
        return "purple";
    return "pink";
}

// The tones of a palette: those of at least TONE_MIN accents, else the most
// common one.
function tonesOf(palette) {
    if (!palette)
        return [];
    const count = {};
    for (const k of ACCENTS) {
        const t = toneOf(palette[k]);
        count[t] = (count[t] ?? 0) + 1;
    }
    const out = TONES.filter(t => (count[t] ?? 0) >= TONE_MIN);
    if (out.length > 0)
        return out;
    let best = "";
    for (const t of TONES)
        if ((count[t] ?? 0) > (count[best] ?? 0))
            best = t;
    return best === "" ? [] : [best];
}

// The filter's swatches: [{ tone, color }] for the tones some image has, in
// TONES order. The colour is that tone's most vivid accent among those
// palettes (for greys, the one closest to mid-light), so every swatch is a
// Wallust colour.
function swatches(palettes) {
    const best = {};
    for (const palette of palettes) {
        const tones = tonesOf(palette);
        for (const k of ACCENTS) {
            const color = palette[k];
            const tone = toneOf(color);
            if (!tones.includes(tone))
                continue;
            const c = hsl(color);
            const score = tone === "grey" ? -Math.abs(c.l - 0.6) : c.s * (1 - Math.abs(c.l - 0.55));
            if (best[tone] === undefined || score > best[tone].score)
                best[tone] = { color: color, score: score };
        }
    }
    return TONES.filter(t => best[t] !== undefined).map(t => ({ tone: t, color: best[t].color }));
}
