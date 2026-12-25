.pragma library
.import "wallpaperLogic.js" as Wallpapers

// Wallpaper Engine backgrounds (COMPONENT_SPECS.md §20.6). Pure, so it can be
// unit tested: the fixed scripts EngineService runs, reading the library and
// linux-wallpaperengine's arguments. Paths are data: they reach the scripts
// only as arguments.

const PROGRAM = "linux-wallpaperengine";
const FPS = { min: 5, max: 240, def: 30 };
// Frames drawn before the capture the colours come from (scenes load their
// parts during the first ones).
const CAPTURE_FRAMES = 30;
// Longest wait for that capture, in tenths of a second.
const CAPTURE_WAIT = 250;
// A background that stops by itself is started again after RETRY_MS, at most
// MAX_RETRIES times until one runs for STEADY_MS.
const RETRY_MS = 5000;
const MAX_RETRIES = 3;
const STEADY_MS = 600000;
// What linux-wallpaperengine can draw. "web" ones crash it (checked
// 2026-12-24), so they are listed but never started.
const SUPPORTED = ["scene", "video"];
const KNOWN = ["scene", "video", "web", "application"];

// Workshop wallpapers of supported types that the program (r643) draws wrong,
// found by drawing a whole library (2026-12-24, P5-032): white, black, in
// pieces, without their subject or a crash. Marked like the other types it
// cannot show (user decision, 2026-12-24); to check again when it is updated.
const BROKEN = ["2910304398", "3355312005", "2578225503", "3140318938", "3389211513", "3395777145"];

// Lists the library: "\t<its folder>" and then
// "<background's folder name>\t<project.json>", each ending in NUL. $1 is the
// folder chosen: the library itself, or the Steam, Steam library or
// Wallpaper Engine folder it belongs to; "" looks for it in every library of
// the Steam installed below the home $2 (package, Flatpak or Snap). Exit 2:
// not found. Only read, never written.
const SCAN_SCRIPT = 'w=workshop/content/431960; has() { set -- "$1"/*/project.json; [ -f "$1" ]; }; lib=""; '
    + 'if [ -n "$1" ]; then for c in "$1" "$1/steamapps/$w" "$1/$w" "${1%/common/wallpaper_engine}/$w"; do if has "$c"; then lib=$c; break; fi; done; '
    + 'else for s in "$2/.local/share/Steam" "$2/.steam/steam" "$2/.steam/root" "$2/.var/app/com.valvesoftware.Steam/.local/share/Steam" "$2/snap/steam/common/.local/share/Steam"; do '
    + '[ -d "$s/steamapps" ] || continue; '
    + 'lib=$({ echo "$s"; sed -n "s/^[[:space:]]*\\"path\\"[[:space:]]*\\"\\(.*\\)\\"[[:space:]]*\\$/\\1/p" "$s/steamapps/libraryfolders.vdf" 2>/dev/null; } '
    + '| while IFS= read -r d; do if has "$d/steamapps/$w"; then printf "%s" "$d/steamapps/$w"; break; fi; done); [ -n "$lib" ] && break; done; fi; '
    + '[ -n "$lib" ] || exit 2; printf "\\t%s\\0" "$lib"; for f in "$lib"/*/project.json; do [ -f "$f" ] || continue; '
    + 'd=${f%/project.json}; printf "%s\\t" "${d##*/}"; head -c 65536 "$f" | tr -d "\\000"; printf "\\0"; done';

// Wallpaper Engine's own effects with one file corrected, for
// linux-wallpaperengine's --assets-dir: since Wallpaper Engine's update of
// 2026-12-14 the program cannot compile any particle (its issue 761: it reads
// common_softblending.h even where it is switched off). Can go once its fix
// (pull request 763) is in the installed version. $1 the effects in Steam,
// only read; $2 the copy, made of hard links when it is on the same disk (the
// program refuses symbolic ones), so it takes no space, and made again when
// Steam changes the effects. Prints the folder to use, nothing for the
// program's own choice.
const ASSETS_SCRIPT = 'src=$1; dst=$2; h=shaders/common_softblending.h; [ -f "$src/$h" ] || exit 0; '
    + 'grep -q "ifdef SOFTBLEND_DEPTH_SAMPLER" "$src/$h" && exit 0; '
    + 'if [ -f "$dst/.done" ] && [ -z "$(find "$src" -cnewer "$dst/.done" -print -quit)" ]; then echo "$dst"; exit 0; fi; '
    + 'tmp="$dst.new"; rm -rf "${tmp:?}"; mkdir -p "${dst%/*}" || exit 1; '
    + 'cp -al "$src" "$tmp" 2>/dev/null || { rm -rf "${tmp:?}"; cp -r --reflink=auto "$src" "$tmp"; } || { rm -rf "${tmp:?}"; exit 1; }; '
    // The link is removed first: writing through it would change Steam's file.
    + 'rm -f "$tmp/$h" && { echo "#ifdef SOFTBLEND_DEPTH_SAMPLER"; cat "$src/$h"; printf "\\n#endif\\n"; } >"$tmp/$h" && touch "$tmp/.done" && rm -rf "${dst:?}" && mv "$tmp" "$dst" && echo "$dst"';

// Where Steam keeps Wallpaper Engine's effects, from its library's folder, or
// "" when that is not Steam's.
function assetsOf(library) {
    const m = /^(.*)\/workshop\/content\/431960$/.exec(String(library ?? ""));
    return m === null ? "" : `${m[1]}/common/wallpaper_engine/assets`;
}

// Runs a background: $1 the capture to be made, $2 "1" to leave the program
// without any sound server, then the command. The still image is drawn by awww
// on the same layer, where the last to come is on top, so awww goes first
// (at login both start at once): at most about 5 seconds, as a query without
// its daemon takes half a second.
const START_SCRIPT = 'cap=$1; mute=$2; shift 2; (umask 077; mkdir -p "${cap%/*}"); rm -f "$cap"; '
    + 'if command -v awww >/dev/null 2>&1; then i=0; until awww query >/dev/null 2>&1; do i=$((i+1)); [ $i -ge 8 ] && break; sleep 0.1; done; fi; '
    + 'if [ "$mute" = 1 ]; then export PIPEWIRE_REMOTE=/nonexistent PULSE_SERVER=/nonexistent SDL_AUDIODRIVER=dummy; fi; exec "$@"';

// Waits up to $4 tenths of a second for the capture $1 to be whole (a JPEG
// ends in FF D9) and keeps it as $2, unless $2 is newer than the background's
// project.json $3 (its colours are then already made),
// with a reduced copy for Wallust in small/. Prints
// "<device>-<inode>\t<size>\t<mtime>" of $2. Exit 4: no capture.
const CAPTURE_SCRIPT = 'i=0; until [ -s "$1" ] && [ "$(tail -c 2 "$1" | od -An -tx1 | tr -d " \\n")" = ffd9 ]; do i=$((i+1)); [ $i -ge "$4" ] && exit 4; sleep 0.1; done; '
    + 'if [ -s "$2" ] && [ "$2" -nt "$3" ]; then rm -f "$1"; else chmod 600 "$1" && mv -f "$1" "$2" || exit 1; fi; '
    + 'small="${2%/*}/small/${2##*/}"; if ! [ "$small" -nt "$2" ]; then (umask 077; mkdir -p "${small%/*}"; '
    + 'if command -v vipsthumbnail >/dev/null 2>&1; then vipsthumbnail "$2" -s 1280x1280 -o "$small[Q=92,strip]"; elif command -v magick >/dev/null 2>&1; then magick "$2" -thumbnail 1280x1280 -quality 92 "$small"; fi; '
    + '[ -s "$small" ] || cp -f "$2" "$small") >/dev/null 2>&1; fi; '
    + 'find "$2" -maxdepth 0 -printf "%D-%i\\t%s\\t%T@"';

function validId(id) {
    return /^[A-Za-z0-9_-]{1,64}$/.test(String(id ?? ""));
}

// A file name inside a background's folder, or "".
function safeFile(name) {
    const n = typeof name === "string" ? name : "";
    // eslint-disable-next-line no-control-regex
    return n === "" || n.startsWith("/") || n.split("/").includes("..") || /[\u0000-\u001f\u007f]/.test(n) ? "" : n;
}

// SCAN_SCRIPT's output: { folder, items }, the library found ("" for none) and
// its backgrounds [{ engine: id, type, name, rel, dir, file, preview, supported }] by name. Those
// without a type or a file to show are left out.
function parseScan(output) {
    const out = [];
    let dir = "";
    for (const record of String(output ?? "").split("\u0000")) {
        const tab = record.indexOf("\t");
        if (tab === 0) {
            dir = record.slice(1);
            continue;
        }
        const id = tab > 0 ? record.slice(0, tab) : "";
        if (!validId(id))
            continue;
        let data;
        try {
            data = JSON.parse(record.slice(tab + 1).replace(/^\uFEFF/, ""));
        } catch (e) {
            continue;
        }
        const type = String(data?.type ?? "").toLowerCase();
        if (!KNOWN.includes(type) || safeFile(data.file) === "")
            continue;
        // eslint-disable-next-line no-control-regex
        const title = String(data.title ?? "").replace(/[\u0000-\u001f\u007f]+/g, " ").trim().slice(0, 200) || id;
        const preview = safeFile(data.preview);
        out.push({ engine: id, type: type, name: title, rel: title, dir: `${dir}/${id}`, file: safeFile(data.file),
            preview: preview === "" ? "" : `${dir}/${id}/${preview}`, supported: SUPPORTED.includes(type) && !BROKEN.includes(id) });
    }
    out.sort((a, b) => Wallpapers.naturalCompare(a.name, b.name));
    return { folder: dir, items: out };
}

// The selector's entries: `path` and `key` are those of the background's
// still image once it has been shown (`stills`: [{ path, name, key }], named
// by id), else its preview and "".
function entries(items, stills) {
    const byId = new Map((stills ?? []).map(s => [s.name, s]));
    return items.map(i => {
        const still = byId.get(i.engine);
        return Object.assign({}, i, { path: still?.path ?? i.preview, key: still?.key ?? "" });
    });
}

function fpsOf(value) {
    const n = Math.round(Number(value));
    return isFinite(n) && n >= FPS.min && n <= FPS.max ? n : FPS.def;
}

// linux-wallpaperengine's command for `item` on `screens` (output names).
// Always without sound (user decision, 2026-12-24): "--silent" for all; a
// scene may still listen to what is playing, to move with it.
function command(item, screens, options, capture) {
    const out = [PROGRAM, "--silent", "--layer", "background", "--fps", String(fpsOf(options?.fps))];
    if (item.type === "video")
        out.push("--no-audio-processing");
    if (options?.mouse === false)
        out.push("--disable-mouse");
    if (options?.parallax === false)
        out.push("--disable-parallax");
    if ((options?.assets ?? "") !== "")
        out.push("--assets-dir", options.assets);
    out.push("--screenshot", capture, "--screenshot-delay", String(CAPTURE_FRAMES));
    for (const s of screens)
        out.push("--screen-root", s, "--scaling", "fill", "--bg", item.dir);
    return out;
}

// The whole command of a run. The program ends with mao-shell, also when it
// is paused (KILL, as a stopped process does not see TERM).
function startCommand(item, screens, options, capture) {
    return ["setpriv", "--pdeathsig", "KILL", "sh", "-c", START_SCRIPT, "sh", capture, item.type === "video" ? "1" : "0"]
        .concat(command(item, screens, options, capture));
}

// CAPTURE_SCRIPT's output as the still image of `item` at `path`, or null.
function parseStill(output, path, item) {
    const m = /^(\d+-\d+)\t(\d+)\t(\d+(?:\.\d+)?)$/.exec(String(output ?? "").trim());
    return m === null ? null : { path: path, rel: item.engine, name: item.engine,
        key: Wallpapers.keyOf(m[1], m[2], m[3]), source: Wallpapers.smallPath(path) };
}
