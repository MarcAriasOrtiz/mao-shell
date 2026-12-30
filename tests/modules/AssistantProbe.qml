import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.assistant

// Sets the assistant's key (tests/integration/assistant-service.sh, P6-001),
// which normal IPC cannot. Only with a stand-in for the secret service.
Item {
    IpcHandler {
        target: "assistantProbe"

        function remove(id: string): string {
            AssistantService.removeConversation(id);
            return "ok";
        }

        function removeAll(): string {
            AssistantService.removeConversations();
            return "ok";
        }

        function setKey(text: string): string {
            return Quickshell.env("MAO_SHELL_SECRET_TOOL") ? AssistantService.setKey(text) || "ok" : "refused";
        }

        function clearKey(): string {
            return Quickshell.env("MAO_SHELL_SECRET_TOOL") ? AssistantService.clearKey() || "ok" : "refused";
        }
    }
}
