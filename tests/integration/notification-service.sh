#!/usr/bin/env bash
# Integration test for services/notifications/NotificationService.qml
# (P3-009), on a private session bus (lib/dbus.sh) with notify-send and gdbus
# as clients: the user's notification daemon (dunst) is never replaced, and
# the user's session bus is never asked for the name.
#
# - without the private-bus flags the server is disabled and claims nothing;
# - an owned name is reported as "busy" and not fought over;
# - notifications keep app, summary, body, urgency and actions; actions,
#   expiry, replacement, dismissal and application close work; the history
#   is bounded; bodies are not logged.

set -euo pipefail

TEST_NAME="notification-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/dbus.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/dbus.sh"
# shellcheck source=tests/integration/lib/fakes.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/fakes.sh"

trap 'stop_fakes; stop_shell; stop_private_bus; cleanup' EXIT

NAME=org.freedesktop.Notifications
snap() { ipc notifications snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
active() { snap '[.notifications[].id]'; }
owned() { busctl --user status "$NAME" >/dev/null 2>&1; }
notify() { notify-send -p "$@"; }
private_shell() { start_shell MAO_SHELL_PRIVATE_BUS=1 MAO_SHELL_USER_BUS="$user_bus_address"; }

for tool in notify-send gdbus busctl; do
    command -v "$tool" >/dev/null || { echo "$TEST_NAME: $tool is not installed" >&2; exit 1; }
done

# The owner of the name on the user's bus, read-only, to check it is untouched.
user_owner() { DBUS_SESSION_BUS_ADDRESS="$user_bus_address" busctl --user status "$NAME" 2>/dev/null | grep -E '^(PID|Comm)=' || true; }
user_owner_before="$(user_owner)"

start_private_bus

section "disabled outside a private bus"
start_shell
wait_for "disabled" is .status '"disabled"'
sleep 0.5
check "name not claimed" bash -c "! busctl --user status $NAME"
stop_shell
start_shell MAO_SHELL_PRIVATE_BUS=1 MAO_SHELL_USER_BUS="$DBUS_SESSION_BUS_ADDRESS"
wait_for "disabled when the bus is the user's bus" is .status '"disabled"'
stop_shell

section "name already owned"
start_fake other name_holder.py "$NAME" "$NAME"
private_shell
wait_for "busy" is .status '"busy"'
expect "owner reported" "$(snap .errorString)" '"org.freedesktop.Notifications is already owned by python3"'
check "busy warning logged" grep -q "mao.services.notifications: org.freedesktop.Notifications is already owned" "$log"
stop_shell
stop_fake other
wait_for "name released by the other owner" bash -c "! busctl --user status $NAME"

section "serving"
private_shell
wait_for "ready" is .status '"ready"'
wait_for "name owned by the shell" owned
expect "owner is quickshell" "$(busctl --user status "$NAME" | sed -n 's/^PID=//p')" "$qs_pid"

section "fields"
id1="$(notify -a mao-test -u critical -i dialog-information "Summary one" "SECRET-BODY one")"
wait_for "notification listed" is '[.notifications[] | [.id, .appName, .summary, .body, .urgency]]' "[[${id1},\"mao-test\",\"Summary one\",\"SECRET-BODY one\",\"critical\"]]"
check "image from notify-send -i" bash -c "[[ \$(qs ipc --pid $qs_pid call notifications snapshot | jq -r '.notifications[0].image') == *dialog-information* ]]"
expect "critical default expiry 10 s" "$(snap ".notifications[0].expiresInMs")" "10000"
expect "in history, unread, active" "$(snap '[.history[0] | .id, .read, .closed]')" "[${id1},false,null]"
expect "unread count" "$(snap .unreadCount)" "1"

section "replacement"
id2="$(notify -a mao-test -r "$id1" -u critical "Summary two" "SECRET-BODY two")"
expect "same id" "$id2" "$id1"
wait_for "content replaced" is '[.notifications[] | .summary]' '["Summary two"]'
expect "history updated, not duplicated" "$(snap '[.history | length, .[0].summary]')" '[1,"Summary two"]'

section "dismiss and application close"
expect "dismiss" "$(ipc notifications dismiss "$id1")" "ok"
wait_for "dismissed notification gone" is "$(printf '[.notifications[] | select(.id == %s)] | length' "$id1")" 0
expect "history says dismissed" "$(snap "[.history[] | select(.id == $id1) | .closed]")" '["dismissed"]'
expect "unknown id" "$(ipc notifications dismiss 99999)" "error: no such notification"
id3="$(notify -a mao-test -t 0 "Persistent" "SECRET-BODY three")"
wait_for "persistent notification never expires" is "$(printf '.notifications[] | select(.id == %s) | .expiresInMs' "$id3")" 0
gdbus call --session --dest "$NAME" --object-path /org/freedesktop/Notifications \
    --method org.freedesktop.Notifications.CloseNotification "$id3" >/dev/null
wait_for "closed by the application" is "$(printf '[.history[] | select(.id == %s) | .closed]' "$id3")" '["closed"]'

section "expiry"
id4="$(notify -a mao-test -t 800 "Short" "SECRET-BODY four")"
wait_for "listed" is "$(printf '[.notifications[] | select(.id == %s)] | length' "$id4")" 1
expect "application timeout honoured" "$(snap "[.notifications[] | select(.id == $id4) | .expiresInMs]")" "[800]"
wait_for "expired after 0.8 s" is "$(printf '[.history[] | select(.id == %s) | .closed]' "$id4")" '["expired"]'
id5="$(notify -a mao-test "Default" "SECRET-BODY five")"
expect "normal default expiry 5 s" "$(snap "[.notifications[] | select(.id == $id5) | .expiresInMs]")" "[5000]"
sleep 4
expect "still there after 4 s" "$(snap "[.notifications[] | select(.id == $id5)] | length")" "1"
wait_for "expired after 5 s" is "$(printf '[.history[] | select(.id == %s) | .closed]' "$id5")" '["expired"]'

section "actions"
notify-send -a mao-test -A open=Open -A later=Later "With actions" "SECRET-BODY six" >"$tmp/action.out" &
sender=$!
wait_for "actions listed" is '[.notifications[] | select(.summary == "With actions") | .actions[]]' '[{"id":"open","text":"Open"},{"id":"later","text":"Later"}]'
id6="$(snap '.notifications[] | select(.summary == "With actions") | .id')"
expect "unknown action refused" "$(ipc notifications invokeAction "$id6" nope)" "error: no such action"
expect "invoke action" "$(ipc notifications invokeAction "$id6" open)" "ok"
wait "$sender" || true
expect "the application received the action" "$(cat "$tmp/action.out")" "open"
wait_for "notification closed after its action" is "$(printf '[.notifications[] | select(.id == %s)] | length' "$id6")" 0

section "raw D-Bus call"
idg="$(gdbus call --session --dest "$NAME" --object-path /org/freedesktop/Notifications \
    --method org.freedesktop.Notifications.Notify gdbus-app 0 mail-unread "Raw" "SECRET-BODY raw" '[]' '{}' 0 | sed -E 's/.*uint32 ([0-9]+).*/\1/')"
wait_for "app icon from a raw Notify call" is "$(printf '.notifications[] | select(.id == %s) | .appIcon' "$idg")" '"mail-unread"'
ipc notifications dismiss "$idg" >/dev/null

section "history"
expect "mark all read" "$(ipc notifications markAllRead)" "ok"
expect "nothing unread" "$(snap .unreadCount)" "0"
for i in $(seq 1 105); do notify -a bulk -u low -t 0 "Bulk $i" "SECRET-BODY bulk" >/dev/null; done
wait_for "all in the history" is '[.history[] | select(.appName == "bulk")] | length' 105
expect "newest first" "$(snap '.history[0].summary')" '"Bulk 105"'
expect "clear history" "$(ipc notifications clearHistory)" "ok"
expect "history empty" "$(snap '.history | length')" "0"

section "history on disk"
hist="$tmp/state/mao-shell/notifications.json"
notify -a kept "Kept summary" "SECRET-BODY kept" >/dev/null
notify -a gone -e "Transient" "SECRET-BODY transient" >/dev/null
wait_for "saved" bash -c "jq -e '.entries | map(.summary) == [\"Kept summary\"]' '$hist'"
expect "readable only by the user" "$(stat -c '%a' "$hist")" "600"
stop_shell
now="$(date +%s)000"
jq -c --argjson old "$((now - 8 * 86400000))" '.entries += [{appName: "old", summary: "Too old", body: "", urgency: "low", time: $old, read: false, closed: "expired"}]' "$hist" >"$tmp/h.json" && cat "$tmp/h.json" >"$hist"
start_shell MAO_SHELL_PRIVATE_BUS=1 MAO_SHELL_USER_BUS="$user_bus_address" MAO_SHELL_DEV_MODULE=tests/modules/NotificationProbe.qml
wait_for "read back; entries older than seven days are gone" is '[.history[] | [.id, .summary, .closed]]' '[[0,"Kept summary","closed"]]'
wait_for "serving again" owned

section "untrusted content"
notify -a "$(printf 'bad\tapp')" -t 0 -i http://example.invalid/x.png "$(printf 'A%.0s' {1..300})" "<b>x</b>" >/dev/null
wait_for "bounded, kept as plain text, control characters removed" is '.notifications[0] | [(.summary | length), .body, .appName]' '[200,"<b>x</b>","bad app"]'
expect "no remote images" "$(snap '.notifications[0].image | startswith("http")')" "false"
ipc notifications dismiss "$(snap '.notifications[0].id')" >/dev/null

section "expiry pause"
ipc probe hold true >/dev/null
idh="$(notify -a hold -t 600 "Held" "x")"
sleep 1.5
expect "not expired while held" "$(active)" "[$idh]"
ipc probe hold false >/dev/null
wait_for "expires after it" is '[.notifications[].id]' '[]'

section "do not disturb"
dnd() { ipc doNotDisturb status | jq -c "$1"; }
expect "off at first" "$(dnd '[.active, .reason]')" '[false,""]'
idn="$(notify -a chat -t 0 "Shown" "x")"
wait_for "a card" is '.popups' "[$idn]"
ipc doNotDisturb set on >/dev/null
wait_for "on" bash -c "[[ \$(qs ipc --pid $qs_pid call doNotDisturb status | jq -r .reason) == manual ]]"
notify -a chat -t 0 "Silenced" "x" >/dev/null
idc="$(notify -a chat -t 0 -u critical "Important" "x")"
wait_for "no card, except the critical one" is '.popups' "[$idc,$idn]"
expect "all in the history" "$(snap '[.history[] | select(.appName == "chat")] | length')" "3"
ipc probe toggleException boss >/dev/null
idb="$(notify -a boss -t 0 "Boss" "x")"
wait_for "an excepted application shows its card" is '.popups' "[$idb,$idc,$idn]"
ipc doNotDisturb set 30 >/dev/null
expect "temporary, about 30 min" "$(dnd '[.reason, (.endsAt / 1000 - now | . > 1700 and . <= 1800)]')" '["temporary",true]'
wait_for "kept in the settings" bash -c "jq -e '.notifications.dnd.until > 0' '$cfg'"
stop_shell
private_shell
wait_for "still on after a restart" bash -c "[[ \$(qs ipc --pid $qs_pid call doNotDisturb status | jq -r .reason) == temporary ]]"
ipc doNotDisturb set off >/dev/null
expect "off" "$(dnd .active)" "false"
expect "bad value" "$(ipc doNotDisturb set maybe)" "error: expected on, off or minutes"
ipc config set notifications.dnd.from "\"$(date -d '-1 hour' +%H:%M)\"" >/dev/null
ipc config set notifications.dnd.to "\"$(date -d '+1 hour' +%H:%M)\"" >/dev/null
ipc config set notifications.dnd.scheduled true >/dev/null
expect "scheduled" "$(dnd .reason)" '"schedule"'
ipc doNotDisturb set off >/dev/null
expect "turned off for the rest of the period" "$(dnd .active)" "false"

section "kind and rules"
one() { snap ".notifications[] | select(.id == $1) | [.urgency, .kind, .expiresInMs]"; }
now_is() { [[ "$(one "$1")" == "$2" ]]; }
ide="$(notify -a disk -c device.error "Error by category" "x")"
wait_for "category" now_is "$ide" '["normal","error",10000]'
idw="$(notify -a disk -i dialog-warning "Warning by icon" "x")"
wait_for "icon" now_is "$idw" '["normal","warning",5000]'
idt="$(notify -a chat -t 0 "error failed critical" "error")"
wait_for "never the text" now_is "$idt" '["normal","info",0]'
ipc doNotDisturb set on >/dev/null
idd="$(notify -a disk -c device.error -t 0 "Silenced error" "x")"
wait_for "listed" now_is "$idd" '["normal","error",0]'
expect "an error does not get through Do Not Disturb" "$(snap ".popups | index($idd)")" "null"
expect "rule" "$(ipc notifications setRule Backup critical -)" "ok"
idr="$(notify -a backup -t 0 "Ruled" "x")"
wait_for "the rule makes it important" now_is "$idr" '["critical","info",0]'
expect "so it gets through" "$(snap ".popups | index($idr) != null")" "true"
expect "bad rule" "$(ipc notifications setRule backup huge -)" "error: invalid rule"
expect "rule removed" "$(ipc notifications setRule backup - -)" "ok"
wait_for "as the application says again" now_is "$idr" '["normal","info",0]'
ipc doNotDisturb set off >/dev/null

section "isolation"
check "bodies and summaries are not logged" bash -c "! grep -qE 'SECRET-BODY|Summary one|Persistent|Silenced|Kept summary' '$log'"
check "name holder refuses to run without the private-bus marker" bash -c "! env -u MAO_SHELL_TEST_PRIVATE_BUS python3 '$repo_root/tests/integration/lib/name_holder.py' $NAME </dev/null"
expect "the user's notification daemon is unchanged" "$(user_owner)" "$user_owner_before"

stop_shell
check "name released when the shell stops" bash -c "! busctl --user status $NAME"
finish
