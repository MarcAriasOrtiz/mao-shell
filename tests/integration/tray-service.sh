#!/usr/bin/env bash
# Integration test for services/tray/TrayService.qml (P4-014), on a private
# session bus (lib/dbus.sh) with fake tray items (lib/fake_tray_item.py): the
# user's tray watcher and applications are never seen or asked for anything.
#
# - outside a private bus, no watcher means "noWatcher" and the name is not
#   claimed; an existing watcher is joined, never taken over;
# - on a private bus the items appear with ids, titles, icons and states that
#   follow changes live; repeated ids get distinct keys;
# - activate, secondary activate and scroll reach the item;
# - menus load, with check marks and submenus; entries are triggered, refused
#   when disabled, and follow layout changes;
# - hidden and passive items are kept off the bar (tray.hidden, showPassive);
# - titles are not logged.

set -euo pipefail

TEST_NAME="tray-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/dbus.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/dbus.sh"
# shellcheck source=tests/integration/lib/fakes.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/fakes.sh"

trap 'stop_fakes; stop_shell; stop_private_bus; cleanup' EXIT

WATCHER=org.kde.StatusNotifierWatcher
ITEM=org.kde.StatusNotifierItem-
snap() { ipc tray snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
item() { printf '.items[] | select(.key == "%s") | %s' "$1" "$2"; }
menu_is() { [[ "$(ipc tray menu "$1" | jq -c "$2")" == "$3" ]]; }
private_shell() { start_shell MAO_SHELL_PRIVATE_BUS=1 MAO_SHELL_USER_BUS="$user_bus_address"; }

for tool in busctl jq; do
    command -v "$tool" >/dev/null || { echo "$TEST_NAME: $tool is not installed" >&2; exit 1; }
done
if ! python3 -c 'import gi; gi.require_version("Gio", "2.0")' 2>/dev/null; then
    echo "$TEST_NAME: python-gobject is not installed" >&2
    exit 1
fi

# The watcher on the user's bus, read-only, to check it is untouched.
user_watcher() { DBUS_SESSION_BUS_ADDRESS="$user_bus_address" busctl --user status "$WATCHER" 2>/dev/null | grep -E '^(PID|Comm)=' || true; }
user_watcher_before="$(user_watcher)"

start_private_bus

section "no watcher outside a private bus"
start_shell
wait_for "noWatcher" is .status '"noWatcher"'
sleep 0.5
check "watcher name not claimed" bash -c "! busctl --user status $WATCHER"
expect "no items" "$(snap .items)" "[]"
stop_shell

section "an existing watcher is joined, not taken over"
start_fake other name_holder.py "$WATCHER" "$WATCHER"
start_shell
wait_for "ready as a host" is .status '"ready"'
check "joined logged" grep -q "mao.services.tray: joined the existing $WATCHER" "$log"
expect "watcher still owned by the other program" "$(busctl --user status "$WATCHER" | grep -E '^Comm=')" "Comm=python3"
stop_shell
stop_fake other

section "items on a private bus"
private_shell
wait_for "ready" is .status '"ready"'
wait_for "shell owns the watcher" busctl --user status "$WATCHER"
start_fake one fake_tray_item.py "$ITEM" one
start_fake two fake_tray_item.py "$ITEM" two pixmap
wait_for "two items" is '[.items[].key] | sort' '["mao-test-one","mao-test-two"]'
expect "title" "$(snap "$(item mao-test-one .title)")" '"Test one"'
expect "status" "$(snap "$(item mao-test-one .status)")" '"active"'
expect "icon by name" "$(snap "$(item mao-test-one '.icon | startswith("image://")')")" "true"
expect "icon from pixels" "$(snap "$(item mao-test-two '.icon | startswith("image://")')")" "true"
expect "shown" "$(snap '[.items[].shown]')" "[true,true]"
expect "has a menu" "$(snap "$(item mao-test-one .hasMenu)")" "true"
start_fake three fake_tray_item.py "$ITEM" one
wait_for "repeated id gets its own key" is '[.items[].key] | sort' '["mao-test-one","mao-test-one#2","mao-test-two"]'
stop_fake three
wait_for "item gone when it quits" is '[.items[].key] | sort' '["mao-test-one","mao-test-two"]'

section "live changes"
fake one "title Secret title"
wait_for "title follows" is "$(item mao-test-one .title)" '"Secret title"'
fake one "tooltip Tip|<b>bold</b> &amp; text"
wait_for "tooltip markup removed" is "$(item mao-test-one .tooltipDescription)" '"bold & text"'
fake one "status NeedsAttention"
wait_for "needs attention" is "$(item mao-test-one .status)" '"needsAttention"'
fake one "status Passive"
wait_for "passive" is "$(item mao-test-one .status)" '"passive"'
expect "passive is not shown" "$(snap "$(item mao-test-one .shown)")" "false"
expect "showPassive" "$(ipc config set tray.showPassive true)" "ok"
wait_for "passive shown with showPassive" is "$(item mao-test-one .shown)" "true"
fake one "status Active"

section "requests"
expect "activate" "$(ipc tray activate mao-test-one)" "ok"
wait_for "Activate reached the item" grep -q "^call Activate" "$tmp/one.out"
expect "secondary activate" "$(ipc tray secondaryActivate mao-test-one)" "ok"
wait_for "SecondaryActivate reached the item" grep -q "^call SecondaryActivate" "$tmp/one.out"
expect "scroll" "$(ipc tray scroll mao-test-one 120 false)" "ok"
wait_for "Scroll reached the item" grep -q "^call Scroll 120 vertical" "$tmp/one.out"
expect "unknown item refused" "$(ipc tray activate nope)" "error: request refused"

section "menus"
ipc tray menu mao-test-one >/dev/null
wait_for "entries loaded" menu_is mao-test-one '[.[].text]' '["Open","Mute","","More","Quit"]'
expect "separator" "$(ipc tray menu mao-test-one | jq -c '.[2].separator')" "true"
expect "checkbox" "$(ipc tray menu mao-test-one | jq -c '.[1] | [.button, .checked]')" '["checkbox",false]'
expect "submenu flag" "$(ipc tray menu mao-test-one | jq -c '[.[].hasChildren]')" "[false,false,false,true,false]"
expect "trigger" "$(ipc tray trigger 1)" "ok"
wait_for "event reached the item" grep -q "^event 2 clicked" "$tmp/one.out"
wait_for "check mark follows" menu_is mao-test-one '.[1].checked' "true"
expect "separator refused" "$(ipc tray trigger 2)" "error: request refused"
expect "submenu entry not triggered directly" "$(ipc tray trigger 3)" "error: request refused"
ipc tray submenu 3 >/dev/null
wait_for "submenu loaded" bash -c "[[ \"\$(qs ipc --pid $qs_pid call tray submenu 3 | jq -c '[.[] | [.text, .enabled]]')\" == '[[\"Option A\",true],[\"Disabled\",false]]' ]]"
expect "disabled refused" "$(ipc tray triggerSubmenu 1)" "error: request refused"
expect "submenu trigger" "$(ipc tray triggerSubmenu 0)" "ok"
wait_for "submenu event reached the item" grep -q "^event 5 clicked" "$tmp/one.out"
check "disabled never sent" bash -c "! grep -q '^event 6' '$tmp/one.out'"
fake one "menu _Abrir"
wait_for "layout change followed" menu_is mao-test-one '.[0].text' '"Abrir"'

section "hidden items"
expect "hide" "$(ipc tray setHidden mao-test-two true)" "ok"
wait_for "hidden is not shown" is "$(item mao-test-two .shown)" "false"
wait_for "saved in the configuration" bash -c "jq -e '.tray.hidden == [\"mao-test-two\"]' '$cfg'"
expect "invalid id refused" "$(ipc tray setHidden '' true)" "error: invalid id"
expect "show again" "$(ipc tray setHidden mao-test-two false)" "ok"
wait_for "shown again" is "$(item mao-test-two .shown)" "true"

section "privacy"
check "titles not logged" bash -c "! grep -q 'Secret title' '$log'"

stop_fakes
stop_shell
stop_private_bus
expect "user's watcher untouched" "$(user_watcher)" "$user_watcher_before"
finish
