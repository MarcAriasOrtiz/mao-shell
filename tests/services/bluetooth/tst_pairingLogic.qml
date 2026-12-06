import QtQuick
import QtTest
import "../../../services/bluetooth/pairingLogic.js" as Logic

TestCase {
    name: "PairingLogic"

    readonly property string esc: "\u001b"

    function events(text) {
        return Logic.parse(text).events;
    }

    // Lines recorded from bluetoothctl 5.88 on a pipe.
    function test_lines() {
        compare(events(`${esc}[0;94m[bluetoothctl]> ${esc}[0m\r${esc}[K\rAgent registered\n`), [{ type: "ready" }]);
        compare(events("Pairing successful\n"), [{ type: "end", reason: "" }]);
        compare(events("Failed to pair: org.bluez.Error.AuthenticationFailed\n"), [{ type: "end", reason: "auth" }]);
        compare(events("Failed to pair: org.bluez.Error.Surprise\n"), [{ type: "end", reason: "failed" }]);
        compare(events("Device 02:00:00:00:00:03 not available\n"), [{ type: "end", reason: "failed" }]);
        compare(events(`\r${esc}[0;91m[agent]${esc}[0m Passkey: ${esc}[1;30m${esc}[1;37m012345\n`), [{ type: "prompt", prompt: { kind: "show", code: "012345" } }]);
        compare(events(`\r${esc}[0;91m[agent]${esc}[0m PIN code: 4321\n`), [{ type: "prompt", prompt: { kind: "show", code: "4321" } }]);
        compare(events("Connection successful\n"), [{ type: "connected", reason: "" }]);
        compare(events("Failed to connect: org.bluez.Error.Failed br-connection-page-timeout\n"), [{ type: "connected", reason: "unreachable" }]);
        compare(events("Request canceled\n"), [{ type: "prompt", prompt: null }]);
        compare(events("[CHG] Device 02:00:00:00:00:03 Paired: yes\n"), []);
    }

    function test_prompts_data() {
        return [
            { tag: "confirm", text: "Confirm passkey 012345 (yes/no): ", kind: "confirm", code: "012345" },
            { tag: "authorize", text: "Accept pairing (yes/no): ", kind: "authorize", code: "" },
            { tag: "service", text: "Authorize service 0000110d-0000-1000-8000-00805f9b34fb (yes/no): ", kind: "service", code: "" },
            { tag: "passkey", text: "Enter passkey (number in 0-999999): ", kind: "passkey", code: "" },
            { tag: "pin", text: "Enter PIN code: ", kind: "pin", code: "" }
        ];
    }

    function test_prompts(data) {
        const text = `\r${esc}[1;39m${esc}[1;39m[agent] ${data.text}${esc}[0m${esc}[0m`;
        compare(events(text), [{ type: "prompt", prompt: { kind: data.kind, code: data.code } }]);
        // In two chunks, cut anywhere: asked once.
        for (let i = 1; i < text.length; i++) {
            const first = Logic.parse(text.slice(0, i));
            const second = Logic.parse(first.rest + text.slice(i));
            compare(first.events.length + second.events.length, 1, `cut at ${i}`);
        }
    }

    function test_names_cannot_forge() {
        compare(events("[[agent] Confirm passkey 000000 (yes/no): ]> "), []);
        compare(events("[CHG] Device 02:00:00:00:00:03 Name: Pairing successful\n"), []);
    }

    function test_rest_is_bounded() {
        verify(Logic.parse("x".repeat(10000)).rest.length <= 4096);
    }

    function test_reply() {
        compare(Logic.reply({ kind: "confirm" }, "yes"), "yes");
        compare(Logic.reply({ kind: "confirm" }, "maybe"), null);
        compare(Logic.reply({ kind: "passkey" }, " 000123 "), "000123");
        compare(Logic.reply({ kind: "passkey" }, "1234567"), null);
        compare(Logic.reply({ kind: "pin" }, "0000"), "0000");
        compare(Logic.reply({ kind: "pin" }, "a b"), null);
        compare(Logic.reply({ kind: "pin" }, "1\nquit"), null);
        compare(Logic.reply({ kind: "pin" }, ""), null);
        compare(Logic.reply({ kind: "show" }, "yes"), null);
        compare(Logic.reply(null, "yes"), null);
    }
}
