pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import "audioLogic.js" as Logic

// Default output (sink) and input (source) devices through Quickshell's
// native PipeWire integration (COMPONENT_SPECS.md §11). Event-driven, nothing
// is polled; the session manager (WirePlumber) stays the authority.
//
//   - sink / source: { id, name, description, volume, muted } of the default
//     device, or null. Volume (0..1, more if another tool set it louder) and
//     mute are null until the node is bound.
//   - sinks / sources: [{ id, name, description, isDefault }] of every device,
//     for device selection.
//   - Requests: setVolume, setMuted, toggleMute and setDefault. They return
//     true when the request was sent; the state above changes only when
//     PipeWire reports it. Requests never set a volume above 100 %.
//
// Status: "initializing" until connected, "ready", or "unavailable" when no
// PipeWire daemon answers within 5 s or the connection is lost. Quickshell
// reconnects by itself when PipeWire comes back.
//
// IPC: `qs ipc call audio snapshot` (JSON), `setVolume <sink|source> <0.4|40%|+5%|-5%>`,
// `setMuted <kind> <true|false>`, `toggleMute <kind>`, `setDefault <kind> <node name>`.
Singleton {
    id: root

    readonly property string status: Logic.status(Pipewire.ready, d.everReady, d.graceOver)
    readonly property string errorString: ""
    readonly property bool available: root.status === "ready"

    readonly property var sink: root.available ? d.summary(Pipewire.defaultAudioSink) : null
    readonly property var source: root.available ? d.summary(Pipewire.defaultAudioSource) : null
    readonly property var sinks: root.available ? d.devices("sink", Pipewire.defaultAudioSink) : []
    readonly property var sources: root.available ? d.devices("source", Pipewire.defaultAudioSource) : []

    // Sets the default device's volume (0..1, clamped).
    function setVolume(kind: string, volume: real): bool {
        const node = d.defaultNode(kind, "setVolume");
        const value = Logic.clampVolume(volume, Logic.MAX_VOLUME);
        if (node === null)
            return false;
        if (value === null) {
            console.warn(log, `setVolume: invalid volume ${volume}`);
            return false;
        }
        node.audio.volume = value;
        console.debug(log, `${kind} volume request ${value}`);
        return true;
    }

    function setMuted(kind: string, muted: bool): bool {
        const node = d.defaultNode(kind, "setMuted");
        if (node === null)
            return false;
        node.audio.muted = muted;
        console.debug(log, `${kind} mute request ${muted}`);
        return true;
    }

    function toggleMute(kind: string): bool {
        const node = d.defaultNode(kind, "toggleMute");
        return node !== null && root.setMuted(kind, !node.audio.muted);
    }

    // Asks the session manager to make the device with this node name the
    // default. Only devices of the matching kind are accepted.
    function setDefault(kind: string, name: string): bool {
        if (!Logic.isKind(kind) || !root.available) {
            console.warn(log, `setDefault: ${root.available ? `unknown kind "${kind}"` : "PipeWire is not available"}`);
            return false;
        }
        const node = d.findDevice(kind, name);
        if (node === null) {
            console.warn(log, `setDefault: no ${kind} named "${name}"`);
            return false;
        }
        if (kind === "sink")
            Pipewire.preferredDefaultAudioSink = node;
        else
            Pipewire.preferredDefaultAudioSource = node;
        console.debug(log, `default ${kind} request ${name}`);
        return true;
    }

    // Pipewire.nodes is an UntypedObjectModel, opaque to the linter.
    // qmllint disable missing-property
    QtObject {
        id: d

        property bool everReady: false
        property bool graceOver: false
        property string lastStatus: ""

        // The fields audioLogic needs, read here so bindings follow them.
        function plain(node: PwNode): var {
            return {
                id: node.id,
                name: node.name,
                description: node.description,
                nickname: node.nickname,
                isSink: node.isSink,
                isStream: node.isStream,
                hasAudio: node.audio !== null,
                ready: node.ready,
                volume: node.audio?.volume ?? NaN,
                muted: node.audio?.muted ?? false
            };
        }

        function summary(node: PwNode): var {
            return node ? Logic.summary(d.plain(node)) : null;
        }

        function devices(kind: string, current: PwNode): var {
            return Pipewire.nodes.values.map(n => d.plain(n))
                .filter(n => Logic.isDevice(n, kind))
                .map(n => ({ id: n.id, name: n.name, description: Logic.displayName(n), isDefault: current !== null && n.id === current.id }));
        }

        // The device node of a kind with this node name, or null.
        function findDevice(kind: string, name: string): PwNode {
            return Pipewire.nodes.values.find(n => n.name === name && Logic.isDevice(d.plain(n), kind)) ?? null;
        }

        // The bound default node of a kind, or null (logged).
        function defaultNode(kind: string, request: string): PwNode {
            if (!Logic.isKind(kind)) {
                console.warn(log, `${request}: unknown kind "${kind}"`);
                return null;
            }
            const node = kind === "sink" ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource;
            if (!root.available || node === null || !node.ready || node.audio === null) {
                console.warn(log, `${request}: no default ${kind} available`);
                return null;
            }
            return node;
        }
    }

    // qmllint enable missing-property

    // Binds the default devices so their volume and mute are known.
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    Connections {
        target: Pipewire

        function onReadyChanged() {
            if (Pipewire.ready)
                d.everReady = true;
        }
    }

    Timer {
        interval: 5000
        running: !d.everReady && !Pipewire.ready
        onTriggered: d.graceOver = true
    }

    onStatusChanged: {
        if (root.status === d.lastStatus)
            return;
        d.lastStatus = root.status;
        if (root.status === "unavailable")
            console.warn(log, d.everReady ? "connection to PipeWire lost" : "PipeWire is not available");
        else
            console.info(log, `status ${root.status}`);
    }

    onSinkChanged: console.debug(log, `sink ${JSON.stringify(root.sink)}`)
    onSourceChanged: console.debug(log, `source ${JSON.stringify(root.source)}`)

    LoggingCategory {
        id: log
        name: "mao.services.audio"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "audio"

        function snapshot(): string {
            return JSON.stringify({
                status: root.status,
                sink: root.sink,
                source: root.source,
                sinks: root.sinks,
                sources: root.sources
            });
        }

        function setVolume(kind: string, value: string): string {
            const current = (kind === "sink" ? root.sink : kind === "source" ? root.source : null)?.volume ?? null;
            const volume = Logic.parseVolume(value, current, Logic.MAX_VOLUME);
            if (volume === null)
                return `error: invalid volume "${value}"`;
            return root.setVolume(kind, volume) ? "ok" : "error: request refused";
        }

        function setMuted(kind: string, muted: string): string {
            const value = Logic.parseBool(muted);
            if (value === null)
                return `error: expected true or false, got "${muted}"`;
            return root.setMuted(kind, value) ? "ok" : "error: request refused";
        }

        function toggleMute(kind: string): string {
            return root.toggleMute(kind) ? "ok" : "error: request refused";
        }

        function setDefault(kind: string, name: string): string {
            return root.setDefault(kind, name) ? "ok" : "error: request refused";
        }
    }
}
