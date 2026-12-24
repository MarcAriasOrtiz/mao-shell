import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.panels

// Test module (P5-019): accepts the pending confirmation of a custom action,
// which normal IPC cannot. Only with MAO_SHELL_TEST_ACTIONS=1, set by the
// actions test, whose actions only touch files in its own folder.
Scope {
    IpcHandler {
        target: "actionProbe"

        function accept(): string {
            if ((Quickshell.env("MAO_SHELL_TEST_ACTIONS") || "") !== "1" || PanelService.dialog === null)
                return "refused";
            PanelService.answer(PanelService.dialog.id, true);
            return "ok";
        }
    }
}
