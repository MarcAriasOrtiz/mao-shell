.pragma library

// Clipboard history on cliphist (COMPONENT_SPECS.md §26). Pure, so it can be
// unit tested: reading `cliphist list`, filtering and the fixed scripts the
// service runs. Contents are data: they only travel through pipes between
// cliphist and wl-copy, never in a command line, and are never logged.

const MAX_SHOWN = 200;
const PREVIEW_WIDTH = 300;
const MAX_PREVIEW_TEXT = 4000;
const MIN_ITEMS = 10;
const MAX_ITEMS = 5000;

// Copies item $2 of database $1 back to the clipboard. wl-copy keeps serving
// it in the background, so its output is detached from the pipe we wait on.
const COPY_SCRIPT = 'cliphist -db-path "$1" decode "$2" | wl-copy >/dev/null 2>&1';
// Deletes item $2 of database $1 (cliphist reads "<id>\t" from its input).
const DELETE_SCRIPT = 'printf "%s\\t\\n" "$2" | cliphist -db-path "$1" delete';
// Writes item $2 of database $1 to $3/preview-$2, readable only by the user,
// after removing the previous preview.
const PREVIEW_SCRIPT = 'umask 077; mkdir -p "$3" && rm -f "$3"/preview-* && cliphist -db-path "$1" decode "$2" > "$3/preview-$2"';
// Prints "external" when a cliphist watcher that is not ours (its parent is
// not this shell) serves the same Wayland display ($1), else "none".
const WATCHERS_SCRIPT = 'for p in $(pgrep -f -- "wl-paste.*--watch cliphist" 2>/dev/null); do '
    + 'parent=$(cut -d" " -f4 /proc/$p/stat 2>/dev/null); [ "$parent" = "$PPID" ] && continue; '
    + 'd=$(tr "\\0" "\\n" < /proc/$p/environ 2>/dev/null | sed -n "s/^WAYLAND_DISPLAY=//p"); '
    + '[ "${d:-wayland-0}" = "$1" ] && { echo external; exit 0; }; done; echo none';

function validId(id) {
    return /^\d{1,10}$/.test(String(id ?? ""));
}

// `cliphist list` output as [{ id, text, image }]: newest first, at most
// MAX_SHOWN; image is null or { format, width, height, size } for binary
// entries ("[[ binary data 12 KiB png 48x48 ]]").
function parseList(output) {
    const out = [];
    for (const line of String(output ?? "").split("\n")) {
        const tab = line.indexOf("\t");
        if (tab <= 0 || !validId(line.slice(0, tab)))
            continue;
        const preview = line.slice(tab + 1);
        const binary = /^\[\[ binary data (.+?) ([a-z0-9+.-]+) (\d+)x(\d+) \]\]$/.exec(preview);
        out.push({
            id: line.slice(0, tab),
            text: binary ? "" : preview,
            image: binary ? { size: binary[1], format: binary[2], width: Number(binary[3]), height: Number(binary[4]) } : null
        });
        if (out.length >= MAX_SHOWN)
            break;
    }
    return out;
}

// Lower case without accents, for comparison.
function normalize(text) {
    return String(text ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}

// Items whose preview has every word of the query; "imagen"/"image" finds
// images. Order is kept (newest first).
function filter(items, query, imageWords) {
    const words = normalize(query).split(/\s+/).filter(w => w !== "");
    if (words.length === 0)
        return items ?? [];
    return (items ?? []).filter(item => {
        const text = item.image ? `${(imageWords ?? []).join(" ")} ${item.image.format}` : item.text;
        const all = normalize(text);
        return words.every(w => all.includes(w));
    });
}

// The history query of a launcher text ("v hola" -> "hola"), or null when it
// is not in clipboard mode. The space is required, as for "c " and "f ".
function query(text) {
    const m = /^v\s+/.exec(String(text ?? ""));
    return m ? String(text).slice(m[0].length) : null;
}

// The history limit, within MIN_ITEMS..MAX_ITEMS (default 750).
function maxItems(value) {
    const n = Math.round(Number(value));
    return isFinite(n) ? Math.min(MAX_ITEMS, Math.max(MIN_ITEMS, n)) : 750;
}

// Run by wl-paste for every new selection. wl-paste also runs it once when it
// starts, with whatever was already copied (for example during a pause):
// that first time only leaves a mark ($1/seen-<wl-paste pid>) and keeps
// nothing, so only what is copied while recording is stored. cliphist itself
// skips copies marked as sensitive (CLIPBOARD_STATE=sensitive).
const STORE_SCRIPT = 'm="$1/seen-$PPID"; if [ -e "$m" ]; then exec cliphist -db-path "$2" -max-items "$3" store; fi; '
    + 'mkdir -p "$1" && : >"$m"; cat >/dev/null';

// The watcher command for one kind ("text" or "image"); marks go to `marks`.
function watcher(kind, marks, db, limit) {
    return ["wl-paste", "--type", kind, "--watch", "sh", "-c", STORE_SCRIPT, "sh", marks, db, String(maxItems(limit))];
}
