#!/usr/bin/env bash
# The assistant's connection (P6-001), for services/assistant/AssistantService.qml.
#
# Usage: assistant.sh chat URL         sends the request read from stdin; writes the
#                                      answer as it arrives and "status<TAB>CODE"
#        assistant.sh models URL       the models of the backend, and the same end
#        assistant.sh key-state URL    set, missing or unavailable (no secret-tool)
#        assistant.sh key-set URL      keeps the key read from stdin
#        assistant.sh key-clear URL    forgets it
#
# URL is the backend's address, such as https://api.deepseek.com. The key is in the
# desktop's secret service (KWallet, GNOME Keyring), one for each host, so that it is
# never sent to another. It is never an argument of a program, nor written or shown.

set -euo pipefail

die() { echo "assistant.sh: $*" >&2; exit 2; }

[[ $# -eq 2 ]] || { sed -n '2,15p' "$0" >&2; exit 2; }
action="$1" url="${2%/}"
[[ "$url" =~ ^(https?)://([A-Za-z0-9.-]+|\[[0-9A-Fa-f:]+\])(:[0-9]{1,5})?(/[A-Za-z0-9._~/-]*)?$ ]] || die "not an address"
scheme="${BASH_REMATCH[1]}" host="${BASH_REMATCH[2],,}${BASH_REMATCH[3]}"
local_host='^(localhost|127\.[0-9]+\.[0-9]+\.[0-9]+|\[::1\])(:|$)'
home_network='^(10\.[0-9]+|192\.168|172\.(1[6-9]|2[0-9]|3[01]))\.[0-9]+\.[0-9]+(:|$)'
if [[ $scheme == http && ! $host =~ $local_host && ! $host =~ $home_network ]]; then die "http is only for the own network"; fi

# The tests' own.
secret_tool="${MAO_SHELL_SECRET_TOOL:-secret-tool}"
has_store() { command -v "$secret_tool" >/dev/null 2>&1; }
key() { has_store && "$secret_tool" lookup application mao-shell-assistant host "$host" </dev/null 2>/dev/null || true; }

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
    if ! has_store; then echo unavailable; elif [[ -n "$(key)" ]]; then echo set; else echo missing; fi
    ;;
key-set)
    has_store || die "secret-tool is not installed"
    IFS= read -r value || true
    [[ "$value" =~ ^[[:graph:]]{8,512}$ ]] || die "not a key"
    printf '%s' "$value" | "$secret_tool" store --label="mao-shell: assistant ($host)" application mao-shell-assistant host "$host"
    ;;
key-clear)
    has_store || die "secret-tool is not installed"
    "$secret_tool" clear application mao-shell-assistant host "$host" </dev/null
    ;;
*) die "unknown action" ;;
esac
