import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.notifications

// Test module (P4-013): what the cards and the panel do with the pointer. Only on a private bus.
Scope {
    IpcHandler {
        target: "probe"

        function hold(on: bool): string {
            if (!NotificationService.isolated)
                return "refused";
            NotificationService.held = on;
            return "ok";
        }

        function toggleException(appName: string): string {
            if (!NotificationService.isolated)
                return "refused";
            DoNotDisturbService.toggleException(appName);
            return "ok";
        }
    }
}
