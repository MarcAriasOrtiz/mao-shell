import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.panels

// Answers the cleanup's confirmation (tests/integration/cleanup.sh,
// P7-001), which normal IPC cannot. Only on a made-up disk.
Item {
    IpcHandler {
        target: "cleanupProbe"

        function dialog(): string {
            return PanelService.dialog?.message ?? "";
        }

        function answer(accepted: bool): string {
            if (!Quickshell.env("MAO_SHELL_CLEANUP_ROOT") || PanelService.dialog === null)
                return "none";
            PanelService.answer(PanelService.dialog.id, accepted);
            return "ok";
        }
    }
}
