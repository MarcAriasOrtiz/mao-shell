import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.panels

// Test module (P4-007): accepts the pending confirmation, which normal IPC
// cannot. Only on a private system bus with a fake logind, so nothing real can
// be confirmed.
Scope {
    IpcHandler {
        target: "probe"

        function accept(): string {
            if ((Quickshell.env("MAO_SHELL_TEST_PRIVATE_BUS") || "") !== "1" || PanelService.dialog === null)
                return "refused";
            PanelService.answer(PanelService.dialog.id, true);
            return "ok";
        }
    }
}
