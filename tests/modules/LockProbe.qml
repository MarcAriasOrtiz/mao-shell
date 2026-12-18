import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.session

// Test module (P5-017): stands in for the lock module headless (registers a
// host, so LockService can lock) and types passwords, which the real shell
// never accepts through IPC.
Scope {
    Component.onCompleted: LockService.registerHost()

    IpcHandler {
        target: "lockProbe"

        function submit(password: string): string {
            return LockService.submit(password) ? "ok" : "refused";
        }
    }
}
