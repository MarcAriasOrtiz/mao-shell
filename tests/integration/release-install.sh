#!/usr/bin/env bash
# The installed mao-shell (scripts/install.sh, update.sh, uninstall.sh and
# mao-shell.sh) with a git repository, a qs, a hyprctl and bars of its own in a
# temporary folder: nothing of the user's is read, started or ended.

set -uo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/mao-shell-test-release.XXXXXX")"
failures=0
bar="mbar$$"
export HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" MAO_SHELL_SOURCE="file://$tmp/source" MAO_SHELL_FALLBACK="$bar" MAO_SHELL_SETTLE=1.5
export PATH="$tmp/bin:$PATH" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
unset XDG_DATA_HOME XDG_CONFIG_HOME XDG_STATE_HOME MAO_SHELL_HOME MAO_SHELL_BIN
app="$HOME/.local/share/mao-shell"
cmd="$HOME/.local/bin/mao-shell"
state="$XDG_RUNTIME_DIR/mao-shell-session"

cleanup() {
    [[ -x "$cmd" ]] && "$cmd" stop --bare >/dev/null 2>&1
    for pid in supervisor qs; do [[ -s "$state/$pid.pid" ]] && kill "$(cat "$state/$pid.pid")" 2>/dev/null; done
    pkill -u "$UID" -x "$bar"
    if [[ $failures -eq 0 ]]; then rm -rf "$tmp"; else echo "kept for inspection: $tmp" >&2; fi
}
trap cleanup EXIT
expect() { if [[ "$2" == "$3" ]]; then echo "  ok   $1"; else echo "  FAIL $1: expected '$3', got '$2'" >&2; failures=$((failures + 1)); fi; }
wait_for() {
    local name="$1"; shift
    for _ in $(seq 1 80); do if "$@" >/dev/null 2>&1; then echo "  ok   $name"; return; fi; sleep 0.1; done
    echo "  FAIL $name (timed out)" >&2; failures=$((failures + 1))
}
version() { cat "$app/$1/VERSION" 2>/dev/null; }
bar_up() { pgrep -u "$UID" -x "$bar"; }
bar_down() { ! bar_up; }
runs() { grep -qx "$1" "$tmp/runs"; }

mkdir -p "$tmp/bin" "$tmp/run" "$HOME/.config/mao-shell" "$tmp/source/scripts"
echo '{"mine":1}' >"$HOME/.config/mao-shell/config.json"
# A qs that notes the version it runs; a release with a file BROKEN ends at once.
cat >"$tmp/bin/qs" <<Q
#!/usr/bin/env bash
dir="\${*: -1}"
cat "\$dir/VERSION" >>"$tmp/runs"
[[ -e "\$dir/BROKEN" ]] && exit 1
echo "INFO: Configuration Loaded"
exec sleep 300
Q
printf '#!/usr/bin/env bash\nexit 0\n' >"$tmp/bin/hyprctl"
printf '#!/usr/bin/env bash\nexit 0\n' >"$tmp/bin/notify-send"
# Its own interpreter line, so that the process has the bar's name.
printf '#!/bin/bash\nwhile true; do sleep 0.2; done\n' >"$tmp/bin/$bar"
chmod +x "$tmp/bin/"*

git -C "$tmp/source" init -q
release() {
    cp "$repo"/scripts/{mao-shell,install,update,uninstall}.sh "$tmp/source/scripts/"
    echo "$1" >"$tmp/source/VERSION"; touch "$tmp/source/shell.qml"
    git -C "$tmp/source" add -A
    git -C "$tmp/source" -c user.name=t -c user.email=t@t commit -qm "$1"
    git -C "$tmp/source" -c user.name=t -c user.email=t@t tag "v$1"
}

release 0.9.0
"$repo/scripts/install.sh" --dry-run >/dev/null
expect "a dry run installs nothing" "$(version current)" ""
"$repo/scripts/install.sh" >/dev/null
expect "installs the latest release" "$(version current)" "0.9.0"
"$repo/scripts/install.sh" >/dev/null
expect "a second time changes nothing" "$(version current)$(version previous)" "0.9.0"
expect "without git's data" "$(ls -d "$app/current/.git" 2>/dev/null)" ""

setsid "$bar" >/dev/null 2>&1 </dev/null &
wait_for "the old bar runs" bar_up
"$cmd" start >/dev/null
wait_for "start runs the release" runs 0.9.0
wait_for "and ends the old bar" bar_down
expect "a second start does nothing" "$("$cmd" start)" "mao-shell: already running"

kill "$(cat "$state/qs.pid")"
wait_for "it is started again when it ends by itself" bash -c "[[ \$(grep -c . '$tmp/runs') -ge 2 ]]"

release 0.10.0
expect "check only tells" "$("$cmd" update --check | grep -o '0\.[0-9]*\.0' | sort -u -V | tr '\n' ' ')$(version current)" "0.9.0 0.10.0 0.9.0"
"$cmd" update >/dev/null
expect "update installs 0.10.0, newer than 0.9.0" "$(version current) $(version previous)" "0.10.0 0.9.0"
wait_for "and restarts with it" runs 0.10.0
expect "with a copy of the settings" "$(cat "$HOME"/.local/state/mao-shell/backups/config-before-0.10.0-*.json)" '{"mine":1}'

touch "$tmp/source/BROKEN"
release 0.11.0
"$cmd" update >/dev/null 2>&1
expect "a release that does not start fails" "$?" "1"
expect "and the one before comes back, with its own previous one" "$(version current) $(version previous)" "0.10.0 0.9.0"
wait_for "running" bash -c "'$cmd' status"
wait_for "the running one is 0.10.0" bash -c "[[ \"\$(tail -1 '$tmp/runs')\" == 0.10.0 ]]"

"$cmd" rollback >/dev/null
expect "rollback goes to the one before" "$(version current) $(version previous)" "0.9.0 0.10.0"
"$cmd" stop >/dev/null
wait_for "stop brings the old bar back" bar_up
expect "status says it does not run" "$("$cmd" status >/dev/null; echo $?)" "1"

touch "$app/current/BROKEN"
"$cmd" start >/dev/null
wait_for "three short runs give up" test -e "$state/failed"
wait_for "and the old bar comes back" bar_up

"$repo/scripts/uninstall.sh" >/dev/null
expect "uninstall leaves only the settings" "$(ls "$app")$(ls "$HOME/.local/bin")$(cat "$HOME/.config/mao-shell/config.json")" '{"mine":1}'

[[ $failures -gt 0 ]] && { echo "release-install: $failures failure(s)" >&2; exit 1; }
echo "release-install: all checks passed"
