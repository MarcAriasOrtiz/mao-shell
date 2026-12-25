.pragma library
.import "../theme/themeLogic.js" as Theme

// Pure logic for LoginThemeService (P5-036): the values of the login screen's
// theme.conf.user (themes/sddm/mao-shell/theme.conf lists them) and the script
// that writes them.

// In a file QSettings reads: quoted, with nothing that ends the line.
function quoted(value) {
    // eslint-disable-next-line no-control-regex
    return `"${String(value ?? "").replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\\/g, "\\\\").replace(/"/g, "\\\"")}"`;
}

// look: { palette, highContrast, language, opacity, blur, motion, scale, font,
// fontMono }. The paths of the background are added by SCRIPT, once copied.
function values(look) {
    const roles = Theme.mapPalette(look.palette, { highContrast: look.highContrast });
    const lines = ["[General]"];
    const add = (key, value) => lines.push(`${key}=${quoted(value)}`);
    add("language", look.language);
    for (const role of ["surface", "surfaceHovered", "text", "textMuted", "primary", "border", "error"])
        add(role, roles[role]);
    add("opacity", look.opacity);
    add("blur", look.blur);
    add("motion", look.motion);
    add("scale", look.scale);
    add("font", look.font);
    add("fontMono", look.fontMono);
    return lines.join("\n");
}

// Arguments: the folder (made by scripts/login-theme.sh for this user), the
// values, the background image and the video ("" for none). A picture is
// copied only when it is another one, without the video's sound; the settings
// change last. Prints "applied", or "missing" without the folder.
const SCRIPT = `[ -d "$1" ] && [ -w "$1" ] || { echo missing; exit 0; }
cd -- "$1" || exit 1
umask 022
copy() {
    [ -n "$2" ] && [ -r "$2" ] || { rm -f -- "$1" "$1.from"; return; }
    from="$2 $(stat -Lc '%s %Y' -- "$2")"
    if [ ! -s "$1" ] || [ "$(cat "$1.from" 2>/dev/null)" != "$from" ]; then
        rm -f -- "$1.new"
        if [ "$1" != video ] || ! command -v ffmpeg >/dev/null || ! ffmpeg -nostdin -v error -y -i "$2" -map 0:v:0 -c copy -f matroska "$1.new" 2>/dev/null; then
            cp -- "$2" "$1.new" || { rm -f -- "$1.new"; return 1; }
        fi
        chmod 644 "$1.new" && mv -f -- "$1.new" "$1" && printf '%s\\n' "$from" >"$1.from"
    fi
    printf '%s="%s"\\n' "$1" "$PWD/$1" >>theme.new
}
printf '%s\\n' "$2" >theme.new || exit 1
copy background "$3" || exit 1
copy video "$4" || exit 1
if cmp -s theme.new theme.conf.user; then rm -f theme.new; else mv -f theme.new theme.conf.user; fi
echo applied`;

function command(directory, text, background, video) {
    return ["sh", "-c", SCRIPT, "sh", directory, text, background, video];
}
