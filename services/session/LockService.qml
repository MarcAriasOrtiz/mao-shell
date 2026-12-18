pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import QtQuick
import qs.services.hyprland

// The lock screen's state and authentication (COMPONENT_SPECS.md §30,
// P5-017). The lock module (modules/lock) shows one WlSessionLock surface per
// monitor while `locked`; it registers itself (registerHost), and without it
// nothing can be locked (`available` false).
//
// Authentication goes through the system PAM stack (PamContext) with
// mao-shell's own configuration (config/pam/mao-shell-lock: the system's
// `login`, as hyprlock), read through `configDirectory`, so /etc/pam.d is not
// changed (MAO_SHELL_PAM_DIR replaces the directory in tests). A password is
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
// IPC: `qs ipc call lock lock`, `status`. There is no way to unlock or to
// send a password through IPC.
Singleton {
    id: root

    readonly property bool available: d.hosts > 0
    readonly property bool locked: d.locked
    readonly property bool busy: pam.active
    readonly property int failures: d.failures
    readonly property string message: d.message
    readonly property string pamMessage: d.pamMessage
    readonly property string pamDirectory: Quickshell.env("MAO_SHELL_PAM_DIR") || Quickshell.shellPath("config/pam")

    signal unlocked()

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
        if (d.locked)
            return true;
        d.failures = 0;
        d.message = "";
        d.pamMessage = "";
        d.locked = true;
        console.info(log, "locked");
        return true;
    }

    // The lock module: the compositor did not lock the session.
    function lockFailed() {
        if (!d.locked)
            return;
        console.warn(log, "the compositor did not lock the session");
        pam.abort();
        d.pending = "";
        d.locked = false;
        d.message = "lock.error.compositor";
    }

    function submit(password: string): bool {
        if (!d.locked || pam.active || typeof password !== "string" || password === "")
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

    QtObject {
        id: d

        property int hosts: 0
        property bool locked: false
        property int failures: 0
        property string message: ""
        property string pamMessage: ""
        // The password typed, only until PAM asks for it.
        property string pending: ""
    }

    PamContext {
        id: pam

        configDirectory: root.pamDirectory
        config: "mao-shell-lock"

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
                d.failures = 0;
                d.message = "";
                d.pamMessage = "";
                d.locked = false;
                root.unlocked();
                return;
            }
            d.failures += 1;
            d.message = result === PamResult.MaxTries ? "lock.error.maxTries" : result === PamResult.Failed ? "lock.error.wrong" : "lock.error.pam";
            console.info(log, `authentication failed (${PamResult.toString(result)}), ${d.failures} so far`);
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
