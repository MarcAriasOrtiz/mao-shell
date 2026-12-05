.pragma library

// Wallpaper selector (COMPONENT_SPECS.md §20). Pure, so it can be unit tested:
// the fixed scripts WallpaperService runs, reading their output, the
// thumbnail plan and the search. Paths are data: they reach the scripts only
// as arguments, never inside a command line.

const EXTENSIONS = ["jpg", "jpeg", "png", "gif", "webp", "bmp", "tif", "tiff"];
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
// thumbnails in $2. Records end in NUL:
//   "w<device>-<inode>\t<size>\t<mtime>\t<path>" for each image ("l" instead
//   of "w" when the path itself is a link),
//   "t<file name>" for each thumbnail (".jpg") or failure mark (".bad").
// $3 is MAX_IMAGES. The extension tests come after it, from EXTENSIONS.
// Exit 2: the root is not a directory.
const SCAN_SCRIPT = 'root=$1; thumbs=$2; max=$3; shift 3; [ -d "$root" ] || exit 2; '
    + 'find -L "$root" -type f \\( "$@" \\) \\( -xtype l -printf "l%D-%i\\t%s\\t%T@\\t%p\\0" -o -printf "w%D-%i\\t%s\\t%T@\\t%p\\0" \\) 2>/dev/null | head -z -n "$max"; '
    + 'if [ -d "$thumbs" ]; then find "$thumbs" -maxdepth 1 -type f \\( -name "*.jpg" -o -name "*.bad" \\) -printf "t%f\\0" 2>/dev/null; fi; true';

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

// Removes the named thumbnails and marks (checked by staleFiles) from $1.
const PRUNE_SCRIPT = 'cd "$1" 2>/dev/null || exit 0; shift; rm -f -- "$@"';

// Applies $1 to every monitor with awww, starting awww-daemon first when it
// is not running (as the user's own script does). $2..$5: transition type,
// duration, fps and bezier. Exit 3: awww is not installed; 4: the daemon did
// not start.
const APPLY_SCRIPT = 'command -v awww >/dev/null 2>&1 || exit 3; '
    + 'if ! awww query >/dev/null 2>&1; then command -v awww-daemon >/dev/null 2>&1 || exit 3; '
    + '(setsid awww-daemon >/dev/null 2>&1 &); i=0; until awww query >/dev/null 2>&1; do i=$((i+1)); [ $i -ge 50 ] && exit 4; sleep 0.1; done; fi; '
    + 'awww img --transition-type "$2" --transition-duration "$3" --transition-fps "$4" --transition-bezier "$5" "$1"';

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
// bad are the keys that have a thumbnail or a failure mark.
function parseScan(output, root) {
    const prefix = String(root).endsWith("/") ? String(root) : `${root}/`;
    const seen = new Map();
    const images = [];
    const thumbs = new Set();
    const bad = new Set();
    let listed = 0;
    for (const record of String(output ?? "").split("\u0000")) {
        if (record.startsWith("t")) {
            const name = record.slice(1);
            const dot = name.lastIndexOf(".");
            const key = name.slice(0, dot);
            if (!validKey(key))
                continue;
            if (name.endsWith(".jpg"))
                thumbs.add(key);
            else if (name.endsWith(".bad"))
                bad.add(key);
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
    return { images: images, thumbs: thumbs, bad: bad, truncated: listed >= MAX_IMAGES };
}

// Images that need a thumbnail: neither made nor failed before.
function missing(images, thumbs, bad) {
    return images.filter(i => !thumbs.has(i.key) && !bad.has(i.key));
}

// Thumbnail and mark file names of images that are gone or changed: keys
// in `thumbs` or `bad` that no image has any more.
function staleFiles(images, thumbs, bad) {
    const keys = new Set(images.map(i => i.key));
    const out = [];
    for (const k of thumbs)
        if (!keys.has(k))
            out.push(`${k}.jpg`);
    for (const k of bad)
        if (!keys.has(k))
            out.push(`${k}.bad`);
    return out;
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
