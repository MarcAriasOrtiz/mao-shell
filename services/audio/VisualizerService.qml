pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.config
import qs.services.media
import qs.services.theme
import "visualizerLogic.js" as Logic

// Audio wave of the bottom bar (P5-011): the system output's spectrum from
// one cava process (PipeWire input, raw ASCII output, BARS values per
// frame at FRAMERATE). cava runs only while it is wanted: the setting
// `visualizer.enabled`, full motion (none with reduced motion or animations
// off), a bottom bar showing it (acquire/release, VisualizerConsumer) and a
// media player playing. Without cava nothing runs and `available` is false.
//
//   values: BARS numbers 0..1 (all 0 while stopped); settings: sides
//   ("both", "left", "right"), height (px), sensitivity (%), smoothing.
//
// IPC: `qs ipc call visualizer status` (JSON).
Singleton {
    id: root

    readonly property var settings: ConfigService.values.visualizer ?? ({})
    readonly property bool enabled: root.settings.enabled ?? true
    readonly property bool playing: MediaService.players.some(p => p.state === "playing")
    readonly property bool wanted: root.enabled && ThemeService.moving && Object.keys(d.consumers).length > 0 && root.playing && d.cava !== false
    readonly property bool running: proc.running
    readonly property bool available: d.cava === true
    readonly property var values: d.values
    readonly property string configPath: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/mao-shell/cava.conf`

    function newKey(): string {
        return `v${d.nextKey++}`;
    }

    function acquire(key: string) {
        if (d.consumers[key])
            return;
        const next = Object.assign({}, d.consumers);
        next[key] = true;
        d.consumers = next;
    }

    function release(key: string) {
        if (!d.consumers[key])
            return;
        const next = Object.assign({}, d.consumers);
        delete next[key];
        d.consumers = next;
    }

    // cava's configuration; a new sensitivity or smoothing starts it again.
    readonly property string cavaConfig: Logic.config(root.settings.sensitivity, root.settings.smoothing)

    onWantedChanged: d.update()
    onCavaConfigChanged: {
        if (proc.running) {
            proc.running = false;
            d.update();
        }
    }

    QtObject {
        id: d

        property var consumers: ({})
        property int nextKey: 1
        // null until checked.
        property var cava: null
        property var values: new Array(Logic.BARS).fill(0)
        property string rest: ""

        function update() {
            if (root.wanted && !proc.running) {
                proc.command = Logic.command(root.cavaConfig, root.configPath);
                proc.running = true;
                console.info(log, "cava started");
            } else if (!root.wanted && proc.running) {
                proc.running = false;
            }
            if (!root.wanted)
                d.values = new Array(Logic.BARS).fill(0);
        }
    }

    Process {
        id: proc

        stdout: SplitParser {
            onRead: line => {
                const frame = Logic.parseFrame(line);
                if (frame !== null)
                    d.values = frame;
            }
        }
        onExited: (code, status) => {
            console.info(log, `cava stopped (${code})`);
            d.values = new Array(Logic.BARS).fill(0);
        }
    }

    // Whether cava is installed, checked once.
    Process {
        id: check

        command: ["sh", "-c", "command -v cava >/dev/null"]
        running: true
        onExited: code => {
            d.cava = code === 0;
            if (!d.cava)
                console.info(log, "cava is not installed; no audio wave");
            d.update();
        }
    }

    Component.onDestruction: proc.running = false

    LoggingCategory {
        id: log
        name: "mao.services.visualizer"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "visualizer"

        function status(): string {
            return JSON.stringify({
                available: root.available, enabled: root.enabled, playing: root.playing,
                consumers: Object.keys(d.consumers).length, running: root.running,
                peak: Math.round(Math.max(...d.values) * 1000) / 1000
            });
        }
    }
}
