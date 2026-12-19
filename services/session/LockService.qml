pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import QtQuick
import qs.services.hyprland
import qs.services.usage

// The lock screen's state and authentication (COMPONENT_SPECS.md §30,
// P5-017). The lock module (modules/lock) shows one WlSessionLock surface per
// monitor while `locked`; it registers itself (registerHost), and without it
// nothing can be locked (`available` false).
//
// Authentication goes through the system PAM stack (PamContext) with the
// system's `login` service in /etc/pam.d, the same stack as hyprlock's,
// only read (a configuration directory of mao-shell's own does not work:
// PAM looks for every included name inside it). Tests set
// MAO_SHELL_PAM_DIR, a directory with a `mao-shell-lock` file of their own. A password is
// only handed to PAM when it asks for it and dropped at once: never logged,
// kept or sent anywhere else. The session is unlocked only when PAM answers
// Success.
//
//   locked; available; busy (PAM working); failures (since locked);
//   message: "" or a translation key (lock.error.*); pamMessage: what PAM
//   last said, for the user (such as faillock's notice);
//   lock(): bool; submit(password): bool (false while busy, unlocked or
//   empty).
//
// The lock state survives a reload of the shell (PersistentProperties):
// reloading never unlocks.
//
// IPC: `qs ipc call lock lock`, `status`. There is no way to unlock or to
// send a password through IPC.
Singleton {
    id: root

    readonly property bool available: d.hosts > 0
    readonly property bool locked: kept.locked
    readonly property bool busy: pam.active
    readonly property int failures: kept.failures
    readonly property string message: d.message
    // Locked from before a reload of the shell (not by a call in this run).
    readonly property bool restored: kept.locked && !d.lockedHere
    readonly property string pamMessage: d.pamMessage
    readonly property string testPamDirectory: Quickshell.env("MAO_SHELL_PAM_DIR") || ""

    signal unlocked()
    // Just before `locked` turns true (the lock module captures the
    // monitors first).
    signal aboutToLock()
    // Just before `locked` turns false after the right password: the lock
    // module keeps the session locked for its way out first.
    signal aboutToUnlock()

    // While the lock module captures the screen with the power menu open:
    // the menu hides its buttons and keeps its blurred backdrop, so the lock
    // screen starts from it (P5-017).
    readonly property bool entering: d.entering

    function setEntering(value: bool) {
        d.entering = value;
    }

    function registerHost() {
        d.hosts += 1;
    }

    function unregisterHost() {
        d.hosts = Math.max(0, d.hosts - 1);
    }

    function lock(): bool {
        if (!root.available) {
            console.warn(log, "cannot lock: no lock screen module");
            return false;
        }
        if (kept.locked)
            return true;
        kept.failures = 0;
        d.message = "";
        d.pamMessage = "";
        root.aboutToLock();
        kept.locked = true;
        d.lockedHere = true;
        console.info(log, "locked");
        return true;
    }

    // The lock module: the compositor did not lock the session. Only for a
    // lock asked in this run: after a reload of the shell the compositor may
    // still hold the session locked from before (it keeps a session locked
    // when its lock goes away), so it stays locked here too.
    function lockFailed() {
        if (!kept.locked)
            return;
        if (!d.lockedHere) {
            console.warn(log, "the lock from before the reload was not taken over; the compositor keeps the session locked");
            return;
        }
        console.warn(log, "the compositor did not lock the session");
        pam.abort();
        d.pending = "";
        kept.locked = false;
        d.message = "lock.error.compositor";
    }

    function submit(password: string): bool {
        if (!kept.locked || pam.active || typeof password !== "string" || password === "")
            return false;
        d.pending = password;
        d.message = "";
        if (!pam.start()) {
            d.pending = "";
            d.message = "lock.error.pam";
            console.warn(log, "PAM could not start");
            return false;
        }
        return true;
    }

    PersistentProperties {
        id: kept

        reloadableId: "maoShellLockState"

        property bool locked: false
        property int failures: 0
    }

    QtObject {
        id: d

        property int hosts: 0
        property bool entering: false
        property string message: ""
        property string pamMessage: ""
        // Locked by a call in this run (not kept from before a reload).
        property bool lockedHere: false
        // The password typed, only until PAM asks for it.
        property string pending: ""
    }

    PamContext {
        id: pam

        configDirectory: root.testPamDirectory === "" ? "/etc/pam.d" : root.testPamDirectory
        config: root.testPamDirectory === "" ? "login" : "mao-shell-lock"

        onResponseRequiredChanged: {
            if (!pam.responseRequired)
                return;
            // One answer per attempt: a second question (such as a new
            // password) ends the attempt.
            if (d.pending !== "") {
                pam.respond(d.pending);
                d.pending = "";
            } else {
                pam.abort();
            }
        }

        onPamMessage: {
            if (!pam.responseRequired)
                d.pamMessage = pam.message;
        }

        onCompleted: result => {
            d.pending = "";
            if (result === PamResult.Success) {
                console.info(log, "unlocked");
                kept.failures = 0;
                d.message = "";
                d.pamMessage = "";
                root.aboutToUnlock();
                kept.locked = false;
                root.unlocked();
                return;
            }
            kept.failures += 1;
            d.message = result === PamResult.MaxTries ? "lock.error.maxTries" : result === PamResult.Failed ? "lock.error.wrong" : "lock.error.pam";
            console.info(log, `authentication failed (${PamResult.toString(result)}), ${kept.failures} so far`);
        }

        onError: error => {
            d.pending = "";
            d.message = "lock.error.pam";
            console.warn(log, `PAM error: ${PamError.toString(error)}`);
        }
    }

    Connections {
        target: HyprlandService

        function onLockRequested() {
            root.lock();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.lock"
        defaultLogLevel: LoggingCategory.Info
    }

    // The time locked counts as a break in the usage statistics (P5-020).
    Binding {
        target: UsageService
        property: "resting"
        value: root.locked
    }

    IpcHandler {
        target: "lock"

        function lock(): string {
            return root.lock() ? "ok" : "unavailable";
        }

        function status(): string {
            return JSON.stringify({ available: root.available, locked: root.locked, busy: root.busy, failures: root.failures, message: root.message });
        }
    }
}
