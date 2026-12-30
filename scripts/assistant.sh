#!/usr/bin/env bash
# The assistant's connection (P6-001), for services/assistant/AssistantService.qml.
#
# Usage: assistant.sh chat URL         sends the request read from stdin; writes the
#                                      answer as it arrives and "status<TAB>CODE"
#        assistant.sh models URL       the models of the backend, and the same end
#        assistant.sh key-state URL    "set" or "missing", and where: "keyring" or "file"
#        assistant.sh key-set URL      keeps the key read from stdin
#        assistant.sh key-clear URL    forgets it
#
# URL is the backend's address, such as https://api.deepseek.com. The key is in the
# desktop's secret service (KWallet, GNOME Keyring), one for each host, so that it is
# never sent to another. Without a secret service it is in a file that only the user can
# read ($XDG_STATE_HOME/mao-shell/assistant-keys). It is never an argument of a
# program, nor shown.

set -euo pipefail

die() { echo "assistant.sh: $*" >&2; exit 2; }

[[ $# -eq 2 ]] || { sed -n '2,17p' "$0" >&2; exit 2; }
action="$1" url="${2%/}"
[[ "$url" =~ ^(https?)://([A-Za-z0-9.-]+|\[[0-9A-Fa-f:]+\])(:[0-9]{1,5})?(/[A-Za-z0-9._~/-]*)?$ ]] || die "not an address"
scheme="${BASH_REMATCH[1]}" host="${BASH_REMATCH[2],,}${BASH_REMATCH[3]}"
local_host='^(localhost|127\.[0-9]+\.[0-9]+\.[0-9]+|\[::1\])(:|$)'
home_network='^(10\.[0-9]+|192\.168|172\.(1[6-9]|2[0-9]|3[01]))\.[0-9]+\.[0-9]+(:|$)'
if [[ $scheme == http && ! $host =~ $local_host && ! $host =~ $home_network ]]; then die "http is only for the own network"; fi

# The tests' own.
secret_tool="${MAO_SHELL_SECRET_TOOL:-secret-tool}"
# Whether something keeps secrets: secret-tool alone is not enough.
has_store() {
    command -v "$secret_tool" >/dev/null 2>&1 || return 1
    [[ -n "${MAO_SHELL_SECRET_TOOL:-}" ]] || grep -q '^org\.freedesktop\.secrets ' <<<"$(busctl --user --no-pager --no-legend list 2>/dev/null || true)"
}
key_dir="${XDG_STATE_HOME:-$HOME/.local/state}/mao-shell/assistant-keys"
key_file="$key_dir/key-$host"
key() {
    local value=""
    if has_store; then value="$("$secret_tool" lookup application mao-shell-assistant host "$host" </dev/null 2>/dev/null || true)"; fi
    if [[ -z "$value" && -f "$key_file" ]]; then value="$(<"$key_file")"; fi
    printf '%s' "$value"
}

request() {
    local key="" headers=(-H "Content-Type: application/json")
    # Without encryption it would be readable on the way.
    if [[ $scheme == https || $host =~ $local_host ]]; then key="$(key)"; fi
    if [[ -n "$key" ]]; then
        # printf is part of bash: the key is not in the list of processes.
        exec 3< <(printf 'Authorization: Bearer %s\n' "$key")
        headers+=(-H "@/dev/fd/3")
    fi
    # -q: not the user's .curlrc. A redirection is not followed. An answer that
    # stops for two minutes is given up. exec: stopping this stops curl.
    exec curl -q -sS -N --proto '=http,https' --connect-timeout 15 --speed-limit 1 --speed-time 120 \
        "${headers[@]}" -w '\nstatus\t%{http_code}\n' "$@"
}

case "$action" in
chat) request --data-binary @- "$url/chat/completions" ;;
models) request --max-time 20 "$url/models" </dev/null ;;
key-state)
    if [[ -n "$(key)" ]]; then state="set"; else state=missing; fi
    if has_store && [[ ! -f "$key_file" ]]; then echo "$state keyring"; else echo "$state file"; fi
    ;;
key-set)
    IFS= read -r value || true
    [[ "$value" =~ ^[[:graph:]]{8,512}$ ]] || die "not a key"
    if has_store; then
        printf '%s' "$value" | "$secret_tool" store --label="mao-shell: assistant ($host)" application mao-shell-assistant host "$host"
        rm -f -- "$key_file"
    else
        umask 077
        mkdir -p "$key_dir"
        chmod 700 "$key_dir"
        new="$(mktemp "$key_dir/.new.XXXXXX")"
        printf '%s\n' "$value" >"$new"
        mv -f -- "$new" "$key_file"
    fi
    ;;
key-clear)
    rm -f -- "$key_file"
    # Nothing to remove is not a failure.
    if has_store; then "$secret_tool" clear application mao-shell-assistant host "$host" </dev/null || [[ -z "$(key)" ]]; fi
    ;;
*) die "unknown action" ;;
esac
