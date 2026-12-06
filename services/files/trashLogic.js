.pragma library

// The home trash (COMPONENT_SPECS.md §25) following the freedesktop Trash
// specification: $XDG_DATA_HOME/Trash with files/<name>, info/<name>.trashinfo
// (Path=, percent-encoded; DeletionDate=) and the optional directorysizes
// cache. Dolphin (KIO) uses the same layout. Pure helpers, so they can be
// tested. Every script works only inside the trash directory: names never
// contain "/" and are never "." or "..", and they are only arguments.

const MAX_ITEMS = 1000;

// Lists the trash ($1): per item "<name>\0<d|f>\0<Path=>\0<DeletionDate=>\0".
// Items whose file or info is missing are left out.
const LIST_SCRIPT = 't=$1; [ -d "$t/info" ] || exit 0; for i in "$t"/info/*.trashinfo; do [ -f "$i" ] || continue; '
    + 'n=${i##*/}; n=${n%.trashinfo}; f="$t/files/$n"; [ -e "$f" ] || [ -L "$f" ] || continue; '
    + 'k=f; [ -d "$f" ] && [ ! -L "$f" ] && k=d; '
    + 'p=$(sed -n "s/^Path=//p" "$i" | head -n 1); w=$(sed -n "s/^DeletionDate=//p" "$i" | head -n 1); '
    + 'printf "%s\\0%s\\0%s\\0%s\\0" "$n" "$k" "$p" "$w"; done; true';

// Shared start of the item scripts: $1 trash, $2 name. Exit 5: refused name.
const ITEM_GUARD = 't=$1; n=$2; case "$n" in ""|.|..|*/*) exit 5;; esac; case "$t" in /*/Trash) ;; *) exit 5;; esac; '
    + 'f="$t/files/$n"; ';

// Removes the item's directorysizes line (its name percent-encoded is $3).
const SIZES_FORGET = 'if [ -f "$t/directorysizes" ]; then awk -v n="$3" \'$3 != n\' "$t/directorysizes" > "$t/directorysizes.mao-shell" && mv -f "$t/directorysizes.mao-shell" "$t/directorysizes"; fi; ';

// Restores item $2 to $4 (its original path): never over an existing file,
// creating the parent folder when needed. Exit 4: the original path is
// taken; 2: the folder could not be made; 3: the move failed.
const RESTORE_SCRIPT = ITEM_GUARD
    + 'd=$4; case "$d" in /*) ;; *) exit 5;; esac; [ -e "$f" ] || [ -L "$f" ] || exit 3; '
    + 'if [ -e "$d" ] || [ -L "$d" ]; then exit 4; fi; mkdir -p -- "${d%/*}/" || exit 2; '
    + 'mv -n -- "$f" "$d" || exit 3; if [ -e "$f" ] || [ -L "$f" ]; then exit 4; fi; '
    + 'rm -f -- "$t/info/$n.trashinfo"; ' + SIZES_FORGET + 'true';

// Deletes item $2 for good, inside the trash only.
const DELETE_SCRIPT = ITEM_GUARD
    + 'rm -rf -- "$f" || exit 3; rm -f -- "$t/info/$n.trashinfo"; ' + SIZES_FORGET + 'true';

// Empties the trash $1: everything in files/ and info/, and directorysizes.
const EMPTY_SCRIPT = 't=$1; case "$t" in /*/Trash) ;; *) exit 5;; esac; '
    + 'for d in "$t/files" "$t/info"; do [ -d "$d" ] && find "$d" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +; done; '
    + 'rm -f -- "$t/directorysizes"; true';

// The trash directory from the data directory, or "".
function trashDir(dataHome, home) {
    const base = String(dataHome ?? "").trim() || (String(home ?? "").trim() === "" ? "" : `${String(home).replace(/\/+$/, "")}/.local/share`);
    // eslint-disable-next-line no-control-regex
    if (!base.startsWith("/") || /[\u0000-\u001f\u007f]/.test(base))
        return "";
    return `${base.replace(/\/+$/, "")}/Trash`;
}

function validName(name) {
    const n = String(name ?? "");
    // eslint-disable-next-line no-control-regex
    return n !== "" && n !== "." && n !== ".." && !n.includes("/") && !/[\u0000]/.test(n);
}

// The original path of an item: Path= decoded; a relative one is relative
// to the home trash's top directory, which for the home trash is not used,
// so only absolute paths are accepted. "" when unusable.
function originalPath(encoded) {
    let p;
    try {
        p = decodeURIComponent(String(encoded ?? ""));
    } catch (e) {
        return "";
    }
    // eslint-disable-next-line no-control-regex
    if (!p.startsWith("/") || /[\u0000-\u001f\u007f]/.test(p) || p.split("/").some(s => s === ".."))
        return "";
    return p.length > 1 ? p.replace(/\/+$/, "") : "";
}

// Percent-encoding of a name as the directorysizes file writes it.
function encodedName(name) {
    return encodeURIComponent(String(name ?? "")).replace(/[!'()*]/g, c => `%${c.charCodeAt(0).toString(16).toUpperCase()}`);
}

// LIST_SCRIPT's output as [{ name, dir (bool), path (original, "" when
// unusable), deleted (ms, 0 when unknown) }], newest first, at most max.
function parseList(output, max) {
    const parts = String(output ?? "").split("\u0000");
    const out = [];
    for (let i = 0; i + 3 < parts.length; i += 4) {
        const name = parts[i];
        if (!validName(name))
            continue;
        const deleted = Date.parse(parts[i + 3]) || 0;
        out.push({ name: name, dir: parts[i + 1] === "d", path: originalPath(parts[i + 2]), deleted: deleted });
    }
    return out.sort((a, b) => b.deleted - a.deleted || (a.name < b.name ? -1 : 1)).slice(0, max ?? MAX_ITEMS);
}

// Exit code of RESTORE_SCRIPT, DELETE_SCRIPT or EMPTY_SCRIPT -> "" or a
// translation key.
function errorFor(exitCode) {
    switch (exitCode) {
    case 0: return "";
    case 2: return "files.trash.error.folder";
    case 4: return "files.trash.error.exists";
    case 5: return "files.trash.error.notFound";
    default: return "files.trash.error.failed";
    }
}
