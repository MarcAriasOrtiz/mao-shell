#!/usr/bin/env bash
# Integration test of the login screen (P5-036): scripts/login-theme.sh in a
# temporary root, without sudo, and LoginThemeService. SDDM's real files are
# never touched. The real greeter, when installed, loads the theme.

set -euo pipefail

TEST_NAME="login-theme"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

export MAO_SHELL_LOGIN_ROOT="$tmp/root"
script="$repo_root/scripts/login-theme.sh"
theme="$tmp/root/usr/share/sddm/themes/mao-shell"
conf="$tmp/root/etc/sddm.conf.d/zz-mao-shell.conf"
data="$tmp/root/var/lib/mao-shell-login"
mkdir -p "$tmp/root/etc/sddm.conf.d" "$tmp/bin"
printf '[Theme]\nCurrent=mine\n' >"$tmp/root/etc/sddm.conf.d/theme.conf"
greeter() { printf '#!/bin/sh\necho "%s"\n' "$1" >"$tmp/bin/greeter"; chmod +x "$tmp/bin/greeter"; }
export MAO_SHELL_GREETER="$tmp/bin/greeter"

section "install"
greeter "Fallback to embedded theme"
check "a theme that does not load is refused" bash -c "! '$script' install >/dev/null 2>&1"
check "and nothing changes" test ! -e "$conf" -a ! -e "$theme"
greeter "Adding view for x"
"$script" install --dry-run >/dev/null
check "dry run changes nothing" test ! -e "$conf" -a ! -e "$theme"
"$script" install >/dev/null
expect "chosen" "$(tail -1 "$conf")" "Current=mao-shell"
check "with the icons themselves" test -f "$theme/icons/power.svg" -a ! -L "$theme/icons"
expect "its values come from the user's folder" "$(readlink "$theme/theme.conf.user")" "/var/lib/mao-shell-login/theme.conf.user"
"$script" install >/dev/null
expect "again" "$("$script" status)" "login-theme: installed"
printf '[Theme]\nCurrent=other\n' >"$tmp/root/etc/sddm.conf"
check "refused when sddm.conf would win" bash -c "! '$script' install >/dev/null 2>&1"
rm "$tmp/root/etc/sddm.conf"

section "kept up to date"
login_is() { [[ "$(ipc loginTheme status)" == "$1" ]]; }
start_shell MAO_SHELL_LOGIN_DIR="$tmp/none"
wait_for "without the folder" login_is missing
check "it is not made" test ! -e "$tmp/none"
mkdir "$tmp/none"
expect "told by the installer" "$(ipc loginTheme refresh)" "ok"
wait_for "written once it is there" login_is applied
stop_shell
start_shell MAO_SHELL_LOGIN_DIR="$data"
wait_for "written" login_is applied
check "fallback palette" grep -qi '^surface="#16161c"' "$data/theme.conf.user"
check "no background without a wallpaper" bash -c "! grep -q '^background=' '$data/theme.conf.user'"
expect "language" "$(ipc config set language '"es"')" "ok"
wait_for "follows" grep -q '^language="es"' "$data/theme.conf.user"
expect "nothing left behind" "$(find "$data" -type f -printf '%f ')" "theme.conf.user "

section "the real greeter"
if command -v sddm-greeter-qt6 >/dev/null; then
    rm "$theme/theme.conf.user"; cp "$data/theme.conf.user" "$theme/"
    seen="$(QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 4 sddm-greeter-qt6 --test-mode --theme "$theme" 2>&1 </dev/null || true)"
    check "shows it" grep -q "Adding view" <<<"$seen"
    expect "without errors" "$(grep -E "$theme|Fallback" <<<"$seen" | grep -vE "Loading (file|theme)" || true)" ""
else
    echo "  skipped: sddm-greeter-qt6 is not installed"
fi

section "uninstall"
"$script" uninstall >/dev/null
check "all removed" test ! -e "$conf" -a ! -e "$theme" -a ! -e "$data"
expect "the user's choice stays" "$(tail -1 "$tmp/root/etc/sddm.conf.d/theme.conf")" "Current=mine"

finish
