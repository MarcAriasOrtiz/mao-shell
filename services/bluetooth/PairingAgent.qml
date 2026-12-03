import Quickshell
import Quickshell.Io
import QtQuick
import "pairingLogic.js" as Logic

// Pairs and connects one device through `bluetoothctl --agent KeyboardDisplay` (bluez-utils),
// because Quickshell 0.3.2 can ask BlueZ to pair but has no agent to answer its
// questions. Owned by BluetoothService. It runs only during a pairing.
//
// - It connects even when the device already counts as connected: pairing opens
//   only the link, without profiles (no audio), and BlueZ soon drops it.
// - Answers go through stdin, never the command line. bluetoothctl would save
//   them in its history, so it gets a cache directory that cannot exist.
// - Stopping it cancels the pairing: BlueZ drops the request of a client that
//   leaves the bus.
// - Output holds names chosen by strangers: only whole expected lines are used,
//   answers are validated, and nothing of it is logged.
Scope {
    id: root

    readonly property bool running: proc.running

    // prompt: { kind, code }, see pairingLogic.js. null: nothing to answer.
    signal prompted(var prompt)
    // Paired; the connection follows.
    signal paired
    // The pairing failed, or the connection ended. reason: "" when BlueZ reports
    // success, else see pairingLogic.js.
    signal finished(string reason)

    function start(address: string) {
        d.address = address;
        d.rest = "";
        d.sent = false;
        d.paired = false;
        d.ended = false;
        proc.running = true;
    }

    function answer(text: string) {
        proc.write(`${text}\n`);
    }

    function stop() {
        d.ended = true;
        proc.running = false;
    }

    QtObject {
        id: d

        property string address: ""
        property string rest: ""
        property bool sent: false
        property bool paired: false
        property bool ended: true

        function end(reason: string) {
            if (d.ended)
                return;
            root.stop();
            root.finished(reason);
        }

        function handle(event: var) {
            if (d.ended)
                return;
            if (event.type === "ready" && !d.sent) {
                d.sent = true;
                proc.write(`pair ${d.address}\n`);
            } else if (d.sent && event.type === "prompt")
                root.prompted(event.prompt);
            else if (d.sent && !d.paired && event.type === "end") {
                if (event.reason !== "") {
                    d.end(event.reason);
                    return;
                }
                d.paired = true;
                root.paired();
                proc.write(`connect ${d.address}\n`);
            } else if (d.paired && event.type === "connected")
                d.end(event.reason);
        }
    }

    Process {
        id: proc

        command: ["env", "XDG_CACHE_HOME=/dev/null", "bluetoothctl", "--agent", "KeyboardDisplay"]
        stdinEnabled: true
        // Prompts do not end in a newline, so the output is read as it comes.
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => {
                const parsed = Logic.parse(d.rest + data);
                d.rest = parsed.rest;
                parsed.events.forEach(event => d.handle(event));
            }
        }
        onExited: d.end("failed")
    }

    Component.onDestruction: proc.running = false
}
