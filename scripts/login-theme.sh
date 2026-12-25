#!/usr/bin/env bash
# mao-shell's login screen for SDDM: installs it, or goes back to the one
# before. Every command that needs root is shown, and sudo asks for it.
#
#   /usr/share/sddm/themes/mao-shell   the theme, root's
#   /var/lib/mao-shell-login           the background and colours, this user's:
#                                      mao-shell keeps them up to date
#   /etc/sddm.conf.d/zz-mao-shell.conf chooses it; removing it is enough to go
#                                      back. No other file of SDDM is changed.
#
# Usage: mao-shell login-theme install|uninstall|status [--dry-run]
#
# If the login screen ever fails: Ctrl+Alt+F3, log in, and
#   sudo rm /etc/sddm.conf.d/zz-mao-shell.conf && sudo systemctl restart sddm

set -euo pipefail

app="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
source_dir="$app/themes/sddm/mao-shell"
# Tests: another root, without sudo.
root="${MAO_SHELL_LOGIN_ROOT:-}"
theme="$root/usr/share/sddm/themes/mao-shell"
data="$root/var/lib/mao-shell-login"
conf="$root/etc/sddm.conf.d/zz-mao-shell.conf"
greeter="${MAO_SHELL_GREETER:-sddm-greeter-qt6}"
action=""
dry_run=0

say() { echo "login-theme: $*"; }
die() { say "$*" >&2; exit 1; }

for arg in "$@"; do
    case "$arg" in
    --dry-run) dry_run=1 ;;
    -h | --help) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    install | uninstall | status) action="$arg" ;;
    *) die "unknown option $arg" ;;
    esac
done
[[ -n "$action" ]] || die "install, uninstall or status?"
[[ $EUID -ne 0 || -n "$root" ]] || die "run it as your user; it asks for sudo itself"

as_root() {
    local -a command=("$@")
    [[ -n "$root" ]] || command=(sudo "$@")
    echo "+ ${command[*]}"
    [[ $dry_run -eq 1 ]] || "${command[@]}"
}

# Whether the greeter loads a theme, without a window. With an error SDDM shows
# its own plain theme, so a broken one never locks anybody out.
loads() {
    local out
    out="$(QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 4 "$greeter" --test-mode --theme "$1" 2>&1 </dev/null || true)"
    if grep -q "Adding view" <<<"$out" && ! grep -qE "$1/[A-Za-z]+\.(qml|js):|Fallback to embedded" <<<"$out"; then return 0; fi
    echo "$out" >&2
    return 1
}

case "$action" in
status)
    if [[ -f "$conf" ]]; then say "installed"; else say "not installed"; fi
    ;;
install)
    [[ -f "$source_dir/Main.qml" ]] || die "the theme is not in $source_dir"
    command -v "$greeter" >/dev/null || die "SDDM (Qt 6) is not installed"
    # A copy with the icons themselves, checked before anything changes.
    staged="$(mktemp -d)"
    trap 'rm -rf "$staged"' EXIT
    cp -RL "$source_dir" "$staged/mao-shell"
    ln -s "/var/lib/mao-shell-login/theme.conf.user" "$staged/mao-shell/theme.conf.user"
    printf '# Written by mao-shell login-theme. Remove this file to go back.\n[Theme]\nCurrent=mao-shell\n' >"$staged/conf"
    chmod -R u=rwX,go=rX "$staged"
    loads "$staged/mao-shell" || die "SDDM cannot load the theme; nothing was changed"
    if grep -qsE '^Current=' "$root/etc/sddm.conf"; then
        die "$root/etc/sddm.conf chooses a theme and wins over $conf: take its Current= line out first"
    fi
    as_root mkdir -p "$(dirname "$theme")" "$(dirname "$conf")"
    as_root rm -rf "$theme.new"
    as_root cp -R --preserve=mode,links "$staged/mao-shell" "$theme.new"
    as_root rm -rf "$theme"
    as_root mv "$theme.new" "$theme"
    if [[ -n "$root" ]]; then as_root install -d -m 755 "$data"; else as_root install -d -m 755 -o "$(id -un)" -g "$(id -gn)" "$data"; fi
    as_root install -m 644 "$staged/conf" "$conf"
    if [[ $dry_run -eq 0 ]]; then
        # The running mao-shell found no folder when it started.
        if timeout 5 qs -p "$app/shell.qml" ipc call loginTheme refresh >/dev/null 2>&1; then
            say "installed; it takes your wallpaper in a few seconds and shows at the next login"
        else
            say "installed; it takes your wallpaper when mao-shell starts"
        fi
    fi
    ;;
uninstall)
    as_root rm -f "$conf"
    as_root rm -rf "$theme" "$data"
    [[ $dry_run -eq 1 ]] || say "removed; the login screen from before is back"
    ;;
esac
