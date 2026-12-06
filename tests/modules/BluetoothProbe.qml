import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.bluetooth

// Test module (P4-011): Bluetooth requests that normal IPC does not offer. Only on
// a private system bus with a fake BlueZ.
Scope {
    id: root

    readonly property bool allowed: (Quickshell.env("MAO_SHELL_TEST_PRIVATE_BUS") || "") === "1"

    IpcHandler {
        target: "probe"

        function pair(address: string): string {
            return root.allowed && BluetoothService.pairDevice(address) ? "ok" : "refused";
        }

        function answer(text: string): string {
            return root.allowed && BluetoothService.answerPairing(text) ? "ok" : "refused";
        }

        function remove(address: string): string {
            return root.allowed && BluetoothService.removeDevice(address) ? "ok" : "refused";
        }

        function scan(on: bool): string {
            BluetoothService.consume("probe", on);
            return "ok";
        }
    }
}
