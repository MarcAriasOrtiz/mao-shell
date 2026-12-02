import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.network

// Test module (P4-010): Wi-Fi requests that normal IPC does not offer. Only on
// a private system bus with a fake NetworkManager.
Scope {
    IpcHandler {
        target: "probe"

        function connectWifi(name: string, password: string): string {
            return (Quickshell.env("MAO_SHELL_TEST_PRIVATE_BUS") || "") === "1" ? NetworkService.connectWifi(name, password) || "ok" : "refused";
        }

        function forgetWifi(name: string): string {
            return (Quickshell.env("MAO_SHELL_TEST_PRIVATE_BUS") || "") === "1" ? NetworkService.forgetWifi(name) || "ok" : "refused";
        }

        function consume(traffic: bool, scan: bool): string {
            NetworkService.consume("probe", traffic, scan);
            return "ok";
        }
    }
}
