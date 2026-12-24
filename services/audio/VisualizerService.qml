pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.config
import qs.services.media
import qs.services.theme
import "visualizerLogic.js" as Logic

// Sound data for the bottom bar's wave (P5-011) and the audio panel's ring
// (P5-023): the system output's spectrum from one cava process (PipeWire
// input, raw ASCII output, BARS values per frame at FRAMERATE). cava runs
// only while it is wanted: full motion (none with reduced motion or
// animations off), something showing it (acquire/release,
// VisualizerConsumer: the wave only with `visualizer.enabled`, the ring
// with `audio.ring`) and a media player playing. Without cava nothing runs
// and `available` is false.
//
//   values: BARS numbers 0..1 (all 0 while stopped); history: the last
//   HISTORY loudness values 0..1, newest first; frames: frames received,
//   frameTime: when the last one came (ms), so a wave can move smoothly
//   between frames. settings: style ("wave", "bars"), sides ("both",
//   "left", "right"), height (px), boost, sensitivity (%), smoothing.
//
// IPC: `qs ipc call visualizer status` (JSON).
Singleton {
    id: root

    readonly property var settings: ConfigService.values.visualizer ?? ({})
    readonly property bool enabled: root.settings.enabled ?? true
    readonly property bool playing: MediaService.players.some(p => p.state === "playing")
    // `enabled` is the bottom bar's wave setting: its consumer checks it, so
    // other consumers (the audio panel's ring) work with the wave off.
    readonly property bool wanted: ThemeService.moving && Object.keys(d.consumers).length > 0 && root.playing && d.cava !== false
    readonly property bool running: proc.running
    readonly property bool available: d.cava === true
    readonly property var values: d.values
    readonly property var history: d.history
    readonly property int frames: d.frames
    readonly property real frameTime: d.frameTime
    readonly property int framerate: Logic.FRAMERATE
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
    // The old process must exit before the new one starts (onExited).
    onCavaConfigChanged: {
        if (proc.running) {
            d.stopping = true;
            proc.running = false;
        }
    }

    QtObject {
        id: d

        property var consumers: ({})
        // Stopped by us (no longer wanted, or a new configuration): once it
        // has exited, check again whether it is wanted. A consumer released
        // and taken again at once (a bar frame made again) wants it back
        // before the old process is gone. A crash is not retried.
        property bool stopping: false
        property int nextKey: 1
        // null until checked.
        property var cava: null
        property var values: new Array(Logic.BARS).fill(0)
        property string rest: ""
        // Running peaks of the gain (Logic.gain): spectrum and loudness.
        property real peak: 0
        property real levelPeak: 0
        property var history: new Array(Logic.HISTORY).fill(0)
        property int frames: 0
        property real frameTime: 0

        function clear() {
            d.values = new Array(Logic.BARS).fill(0);
            d.history = new Array(Logic.HISTORY).fill(0);
        }

        function update() {
            if (root.wanted && !proc.running) {
                proc.command = Logic.command(root.cavaConfig, root.configPath);
                proc.running = true;
                console.info(log, "cava started");
            } else if (!root.wanted && proc.running) {
                d.stopping = true;
                proc.running = false;
            }
            if (!root.wanted)
                d.clear();
        }
    }

    Process {
        id: proc

        stdout: SplitParser {
            onRead: line => {
                const frame = Logic.parseFrame(line);
                if (frame === null)
                    return;
                // Loudness for the travelling wave: lifted strongly when
                // boost is on (quiet speech still makes waves).
                const boost = root.settings.boost ?? true;
                const lv = Logic.gain([Logic.level(frame)], d.levelPeak, 0.985, boost ? 0.04 : 0.3);
                d.levelPeak = lv.peak;
                // Cubed: steady sound stays lower, the beats stand out.
                d.history = Logic.pushHistory(d.history, Math.pow(lv.values[0], 3));
                d.frames = d.frames + 1;
                d.frameTime = Date.now();
                if (boost) {
                    const g = Logic.gain(frame, d.peak);
                    d.peak = g.peak;
                    d.values = g.values;
                } else {
                    d.values = frame;
                }
            }
        }
        onExited: (code, status) => {
            console.info(log, `cava stopped (${code})`);
            d.clear();
            if (d.stopping) {
                d.stopping = false;
                Qt.callLater(d.update);
            }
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
                consumers: Object.keys(d.consumers).length, running: root.running, level: Number((d.history[0] ?? 0).toFixed(3)),
                peak: Math.round(Math.max(...d.values) * 1000) / 1000
            });
        }
    }
}
