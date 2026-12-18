#!/usr/bin/env bash
# Integration test for services/session/LockService.qml (P5-017), headless,
# with PAM configurations of the test's own (pam_permit, pam_deny), so no
# real password is used: nothing locks without a lock module, a refused
# attempt keeps the session locked and counts, an accepted one unlocks, and
# no password reaches the log.

set -euo pipefail

TEST_NAME="lock-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

[[ -e /usr/lib/security/pam_permit.so && -e /usr/lib/security/pam_deny.so ]] || { echo "lock-service: pam_permit or pam_deny missing, skipped"; exit 0; }

st() { ipc lock status | jq -c "$1"; }
mkdir -p "$tmp/pam-deny" "$tmp/pam-permit"
printf 'auth required pam_deny.so\n' >"$tmp/pam-deny/mao-shell-lock"
printf 'auth required pam_permit.so\n' >"$tmp/pam-permit/mao-shell-lock"
secret="probe-secret-$RANDOM"

section "without a lock module"
start_shell MAO_SHELL_PAM_DIR="$tmp/pam-deny" MAO_SHELL_DEV_MODULE=tests/modules/UtilityProbe.qml
wait_for "started" bash -c "[[ \$(qs ipc --pid $qs_pid call lock status 2>/dev/null | jq -c .available) == false ]]"
expect "unavailable" "$(st '[.available, .locked]')" "[false,false]"
expect "lock refused" "$(ipc lock lock)" "unavailable"
stop_shell

section "refused"
start_shell MAO_SHELL_PAM_DIR="$tmp/pam-deny" MAO_SHELL_DEV_MODULE=tests/modules/LockProbe.qml
wait_for "started" bash -c "[[ \$(qs ipc --pid $qs_pid call lock status 2>/dev/null | jq -c .available) == true ]]"
expect "nothing to answer before locking" "$(ipc lockProbe submit "$secret")" "refused"
expect "lock" "$(ipc lock lock)" "ok"
expect "locked" "$(st .locked)" "true"
expect "empty refused" "$(ipc lockProbe submit '')" "refused"
expect "submit" "$(ipc lockProbe submit "$secret")" "ok"
wait_for "refused by PAM" bash -c "[[ \$(qs ipc --pid $qs_pid call lock status | jq -c '[.locked, .busy, .failures, .message]') == '[true,false,1,\"lock.error.wrong\"]' ]]"
expect "again" "$(ipc lockProbe submit "$secret")" "ok"
wait_for "two failures" bash -c "[[ \$(qs ipc --pid $qs_pid call lock status | jq -c .failures) == 2 ]]"
expect "still locked" "$(st .locked)" "true"
stop_shell

section "accepted"
start_shell MAO_SHELL_PAM_DIR="$tmp/pam-permit" MAO_SHELL_DEV_MODULE=tests/modules/LockProbe.qml
wait_for "started again" bash -c "[[ \$(qs ipc --pid $qs_pid call lock status 2>/dev/null | jq -c .available) == true ]]"
expect "lock" "$(ipc lock lock)" "ok"
expect "submit" "$(ipc lockProbe submit "$secret")" "ok"
wait_for "unlocked" bash -c "[[ \$(qs ipc --pid $qs_pid call lock status | jq -c '[.locked, .failures, .message]') == '[false,0,\"\"]' ]]"
expect "nothing more to answer" "$(ipc lockProbe submit "$secret")" "refused"
check "no password in the log" bash -c "! grep -q '$secret' '$log'"

finish
