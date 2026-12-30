#!/usr/bin/env bash
# Integration test for services/assistant/AssistantService.qml and
# scripts/assistant.sh (P6-001) against a local stand-in for the model
# (lib/fake_assistant_server.py) and for secret-tool: nothing leaves the
# machine and the user's keyring is not used.

set -euo pipefail

TEST_NAME="assistant-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/fakes.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/fakes.sh"

trap 'stop_fakes; stop_shell; cleanup' EXIT

for tool in curl jq python3; do
    command -v "$tool" >/dev/null || { echo "$TEST_NAME: $tool is not installed" >&2; exit 1; }
done

script="$repo_root/scripts/assistant.sh"
mkdir -p "$tmp/bin" "$tmp/keys" "$tmp/mao-shell"
# The last argument is the host; what it is given as arguments is noted.
cat >"$tmp/bin/secret-tool" <<'TOOL'
#!/usr/bin/env bash
dir="$(dirname "$0")/../keys"
echo "$*" >>"$dir/../secret.log"
case "$1" in
store) cat >"$dir/${!#}" ;;
lookup) cat "$dir/${!#}" 2>/dev/null ;;
clear) rm -f "$dir/${!#}" ;;
esac
TOOL
chmod +x "$tmp/bin/secret-tool"
export MAO_SHELL_SECRET_TOOL="$tmp/bin/secret-tool"
secret="sk-test-0123456789abcdef"

snap() { ipc assistant snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
requests() { grep -c "^request $1" "$tmp/server.out" || true; }
config() { printf '{"version": 4, "assistant": %s}\n' "$1" >"$cfg"; }

start_fake server fake_assistant_server.py http
port="$(sed -n 's/^port //p' "$tmp/server.out")"
base="http://127.0.0.1:$port"

section "the script"
refused() { ! "$script" "$@" </dev/null >/dev/null 2>&1; }
for url in "http://example.com" "file:///etc/passwd" "https://a@b" "-o/tmp/x" "http://localhost.example.com"; do
    check "refused: $url" refused models "$url"
done
expect "no key" "$("$script" key-state "$base")" "missing keyring"
# Without a secret service: a file of the user.
keys="$tmp/other/mao-shell/assistant-keys"
no_keyring() { env MAO_SHELL_SECRET_TOOL="$tmp/none" XDG_STATE_HOME="$tmp/other" "$script" "$@"; }
expect "without a keyring: none yet" "$(no_keyring key-state "$base")" "missing file"
check "kept" no_keyring key-set "$base" <<<"$secret"
expect "in a file" "$(no_keyring key-state "$base")" "set file"
expect "only the user's" "$(stat -c %a "$keys" "$keys"/* | paste -sd,)" "700,600"
check "used" no_keyring models "$base"
check "forgotten" no_keyring key-clear "$base"
expect "nothing left" "$(no_keyring key-state "$base")$(ls -A "$keys")" "missing file"
expect "sent from the file" "$(requests "GET /models key=Bearer $secret")" "1"
check "not a key" bash -c "! printf 'two words here\n' | '$script' key-set '$base' 2>/dev/null"

section "without a key"
config "{\"backend\": \"deepseek\", \"url\": \"$base\"}"
start_shell MAO_SHELL_SECRET_TOOL="$MAO_SHELL_SECRET_TOOL" MAO_SHELL_DEV_MODULE=tests/modules/AssistantProbe.qml MAO_SHELL_DEV_MODULE_KIND=global
wait_for "started" is .backend '"deepseek"'
before="$(requests .)"
expect "nothing is asked at start" "$before:$(snap .keyState)" '1:"unknown"'
ipc assistant refresh >/dev/null
wait_for "key missing" is .status '"noKey"'
expect "says so" "$(ipc assistant ask hello)" "assistant.error.noKey"
ipc assistant models >/dev/null
expect "nor to check the connection" "$(snap .modelsState)" '"assistant.error.noKey"'
expect "nothing sent" "$(requests .)" "$before"

section "with a key"
expect "not a key" "$(ipc assistantProbe setKey "two words")" "assistant.error.keyFormat"
expect "kept" "$(ipc assistantProbe setKey "$secret")" "ok"
wait_for "ready" is .status '"ready"'
expect "in the store, for its host" "$(cat "$tmp/keys/127.0.0.1:$port")" "$secret"
expect "empty question" "$(ipc assistant ask " ")" "assistant.error.nothing"
expect "asked" "$(ipc assistant ask "hola ñ \"x\" \$(id)")" "ok"
wait_for "answered" is '[.phase, (.messages | length), .error]' '["",2,""]'
# shellcheck disable=SC2016
expect "the answer" "$(snap '.messages[1].text')" '"You said: hola ñ \"x\" $(id)"'
expect "one request, with the key" "$(requests "POST /chat/completions key=Bearer $secret")" "1"
expect "what was sent" "$(sed -n 's/^body {/{/p' "$tmp/server.out" | tail -1 | jq -c '[.model, .stream, .thinking.type, (.messages | map(.role) | join(","))]')" '["deepseek-flash",true,"disabled","system,user"]'
ipc assistant ask again >/dev/null
wait_for "second answer" is '.messages | length' 4
expect "with what was said before" "$(sed -n 's/^body {/{/p' "$tmp/server.out" | tail -1 | jq -c '.messages | length')" "4"
ipc assistant models >/dev/null
wait_for "the models" is '[.modelsState, .models]' '["ok",["another","fake-model"]]'

section "the kept conversations"
kept="$tmp/state/mao-shell/assistant/conversations.json"
list() { ipc assistant conversations | jq -c "$1"; }
listed() { [[ "$(list "$1")" == "$2" ]]; }
wait_for "kept with its answers" bash -c "[[ \$(jq '.conversations[0].messages | length' '$kept') == 4 ]]"
# shellcheck disable=SC2016
expect "its title and only the user's directory" "$(list '.conversations | map([.title, .messages])'):$(stat -c %a "$(dirname "$kept")")" '[["hola ñ \"x\" $(id)",4]]:700'
first="$(list .current | tr -d '"')"
ipc assistant clear >/dev/null
expect "a new one" "$(list .current):$(snap '.messages | length')" '"":0'
ipc assistant ask second >/dev/null
wait_for "two" listed '.conversations | map(.title | .[0:6])' '["second","hola ñ"]'
wait_for "it ends" is .phase '""'
expect "back to the first" "$(ipc assistant open "$first"):$(snap '.messages | length')" "ok:4"
expect "one that does not exist" "$(ipc assistant open nothing)" "unknown"
ipc assistant clear >/dev/null

section "while it answers"
fake server "mode slow"
ipc assistant ask slowly >/dev/null
wait_for "it is written as it comes" is '[.phase, (.answer | startswith("You said: ..."))]' '["writing",true]'
expect "one at a time" "$(ipc assistant ask other)" "assistant.error.answering"
check "neither the key nor the question in the processes" bash -c "! ps -eo args | grep -v grep | grep -qE '${secret}|slowly'"
ipc assistant stop >/dev/null
wait_for "stopped, and what was written stays" is '[.phase, .error, (.messages[-1].text | startswith("You said: ."))]' '["","",true]'
wait_for "the request ends too" grep -q '^gone' "$tmp/server.out"
ipc assistant ask slowly >/dev/null
wait_for "writing" is .phase '"writing"'
ipc assistant clear >/dev/null
wait_for "cleared while writing" is '[.phase, (.messages | length), .answer]' '["",0,""]'
fake server "mode think"
ipc assistant ask thinking >/dev/null
wait_for "thinking" is .phase '"thinking"'
wait_for "and then the answer" is '.messages[-1].text' '"You said: thinking"'

section "errors"
for pair in 401:key 402:credit 404:notFound 429:busy 503:server; do
    fake server "mode ${pair%%:*}"
    ipc assistant ask x >/dev/null
    wait_for "${pair%%:*}" is '[.phase, .error]' "[\"\",\"assistant.error.${pair#*:}\"]"
done
expect "the server's words" "$(snap .errorDetail)" '"said by the server"'
fake server "mode broken"
ipc assistant ask x >/dev/null
wait_for "interrupted" is '[.error, .messages[-1].text]' '["assistant.error.interrupted","You said: "]'
fake server "mode ok"
ipc assistant ask x >/dev/null
wait_for "works again" is '[.error, .messages[-1].text]' '["","You said: x"]'

section "not kept"
config "{\"backend\": \"deepseek\", \"url\": \"$base\", \"keep\": false}"
before="$(list '.conversations | length')"
sleep 0.5
ipc assistant clear >/dev/null
ipc assistant ask private >/dev/null
wait_for "answered" is '.messages[-1].text' '"You said: private"'
expect "but not kept" "$(list '.conversations | length'):$(grep -c private "$kept" || true)" "$before:0"
expect "deleted, one and all" "$(ipc assistantProbe remove "$first"):$(list ".conversations | map(select(.id == \"$first\")) | length"):$(ipc assistantProbe removeAll):$(list '.conversations | length')" "ok:0:ok:0"
wait_for "also from the file" bash -c "[[ \$(jq -c .conversations '$kept') == '[]' ]]"

section "another backend"
config "{\"backend\": \"ollama\", \"url\": \"http://localhost:$port/v1\"}"
wait_for "needs a model" is .status '"noModel"'
config "{\"backend\": \"ollama\", \"url\": \"http://localhost:$port/v1\", \"model\": \"fake-model\"}"
wait_for "ready without a key, and local" is '[.status, .local]' '["ready",true]'
ipc assistant ask local >/dev/null
wait_for "answers" is '.messages[-1].text' '"You said: local"'
expect "the other host's key is not sent" "$(grep '^request POST /v1/chat/completions' "$tmp/server.out" | tail -1)" "request POST /v1/chat/completions key="
config '{"backend": "ollama", "url": "http://127.0.0.1:1/v1", "model": "x"}'
wait_for "changed" is .url '"http://127.0.0.1:1/v1"'
ipc assistant ask x >/dev/null
wait_for "not running" is .error '"assistant.error.notRunning"'
config "{\"backend\": \"deepseek\", \"url\": \"$base\"}"
wait_for "back" is .url "\"$base\""
expect "forgotten" "$(ipc assistantProbe clearKey)" "ok"
wait_for "no key" is .keyState '"missing"'
check "gone from the store" test ! -e "$tmp/keys/127.0.0.1:$port"

check "no key nor conversation in the log" bash -c "! grep -qE '${secret}|You said|slowly|said by the server' '$log'"
check "no key in the settings" bash -c "! grep -rq '$secret' '$cfg' '$tmp/state' '$tmp/cache'"
check "no key in secret-tool's arguments" bash -c "! grep -q '$secret' '$tmp/secret.log'"

finish
