pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "metricsLogic.js" as Logic
import "../../core/commandLogic.js" as Command

// CPU, memory, GPU and temperature readings (COMPONENT_SPECS.md §10).
//
// Polling runs only while something consumes the values: a consumer calls
// acquire(key) when it starts showing them and release(key) when it stops
// (for example in Component.onCompleted / onDestruction).
//
//   - CPU and memory: /proc/stat and /proc/meminfo through FileView, every
//     `metrics.intervalMs` (default 2000, 1000..60000).
//   - GPU: nvidia-smi through CommandRunner, every `metrics.slowIntervalMs`
//     (default 5000, 2000..60000), with backoff after failures. Without
//     nvidia-smi the GPU status is "unavailable" and it is not retried.
//   - Temperatures: hwmon sysfs. The sensors are discovered once (a fixed
//     grep over /sys/class/hwmon), then read through FileView at the slow
//     interval. NVIDIA GPU temperature comes from nvidia-smi.
//
// Status per metric: "idle" (not polled yet), "ready", "unavailable" or
// "error". Values are null until read.
//
// IPC: `qs ipc call metrics snapshot` (JSON, with the number of consumers),
// `acquire <key>`, `release <key>`.
Singleton {
    id: root

    readonly property bool active: Object.keys(d.consumers).length > 0

    // The history starts again each time the values are shown.
    onActiveChanged: {
        if (!root.active)
            d.history = { cpu: [], memory: [], gpu: [] };
    }
    readonly property int interval: Command.clampInterval(ConfigService.values.metrics?.intervalMs, 1000, 60000, 2000)
    readonly property int slowInterval: Command.clampInterval(ConfigService.values.metrics?.slowIntervalMs, 2000, 60000, 5000)

    // CPU usage in percent over the last interval.
    readonly property var cpuUsage: d.cpuUsage
    readonly property string cpuStatus: d.cpuStatus
    // [{ core, usage }]: percent per online core over the last interval.
    readonly property var coreUsage: d.coreUsage
    // { totalKb, availableKb, usedKb, usedPercent }.
    readonly property var memory: d.memory
    readonly property string memoryStatus: d.memoryStatus
    // [{ index, name, utilization, memoryUsedMiB, memoryTotalMiB, temperature,
    // fanPercent }].
    readonly property var gpus: d.gpus
    // { cpu, memory, gpu }: the last percents (metricsLogic.HISTORY_LENGTH),
    // oldest first; kept only while there is a consumer, emptied without.
    readonly property var history: d.history
    readonly property string gpuStatus: d.gpuStatus
    // [{ id, kind, label, celsius }]: cpu, NVMe drives and GPU.
    readonly property var temperatures: d.sensors.map(s => ({ id: s.id, kind: s.kind, label: s.label, celsius: d.tempValues[s.id] ?? null }))
        .concat(d.gpus.filter(g => g.temperature !== null).map(g => ({ id: `gpu${g.index}`, kind: "gpu", label: d.gpus.length > 1 ? `GPU ${g.index}` : "GPU", celsius: g.temperature })))
    // [{ id, label, rpm }]: hwmon fans. One that has never turned is left out,
    // because an empty header also reads 0.
    readonly property var fans: d.fanList.filter(f => (d.fanValues[f.id] ?? null) !== null && d.fanSeen[f.id])
        .map(f => ({ id: f.id, label: f.label, rpm: d.fanValues[f.id] }))
    readonly property string temperatureStatus: d.temperatureStatus

    readonly property string status: [root.cpuStatus, root.memoryStatus].includes("error") ? "degraded" : "ready"
    readonly property string errorString: d.errors.join("; ")

    // A unique consumer key (MetricsConsumer).
    function newKey(): string {
        d.lastKey += 1;
        return `consumer${d.lastKey}`;
    }

    function acquire(key: string) {
        if (d.consumers[key])
            return;
        const next = Object.assign({}, d.consumers);
        next[key] = true;
        d.consumers = next;
        console.debug(log, `acquired by ${key}`);
    }

    function release(key: string) {
        if (!d.consumers[key])
            return;
        const next = Object.assign({}, d.consumers);
        delete next[key];
        d.consumers = next;
        console.debug(log, `released by ${key}`);
    }

    QtObject {
        id: d

        property var consumers: ({})
        property var history: ({ cpu: [], memory: [], gpu: [] })
        property var cpuSample: null
        property var cpuUsage: null
        property var coreSample: null
        property var coreUsage: []
        property int lastKey: 0
        property var fanList: []
        property var fanValues: ({})
        property var fanSeen: ({})
        property string cpuStatus: "idle"
        property var memory: null
        property string memoryStatus: "idle"
        property var gpus: []
        property string gpuStatus: "idle"
        property int gpuFailures: 0
        property var sensors: []
        property var tempValues: ({})
        property string temperatureStatus: "idle"
        property bool discovered: false
        // Number of fast polling ticks, exposed over IPC for tests.
        property int polls: 0

        // Each sensor's FileView reloads on this signal.
        signal readSensors()
        property var errors: []

        // Only while someone shows the values.
        function pushHistory(name: string, value: var) {
            if (!root.active)
                return;
            const next = Object.assign({}, d.history);
            next[name] = Logic.pushHistory(d.history[name], value, Logic.HISTORY_LENGTH);
            d.history = next;
        }

        function setError(metric: string, message: string) {
            const entry = `${metric}: ${message}`;
            if (!d.errors.includes(entry)) {
                console.warn(log, entry);
                d.errors = d.errors.filter(e => !e.startsWith(`${metric}:`)).concat([entry]);
            }
        }

        function clearError(metric: string) {
            if (d.errors.some(e => e.startsWith(`${metric}:`)))
                d.errors = d.errors.filter(e => !e.startsWith(`${metric}:`));
        }

        function setFan(id: string, rpm) {
            if (rpm > 0 && !d.fanSeen[id])
                d.fanSeen = Object.assign({}, d.fanSeen, { [id]: true });
            if (d.fanValues[id] !== rpm)
                d.fanValues = Object.assign({}, d.fanValues, { [id]: rpm });
        }

        function setTemp(id: string, value) {
            if (d.tempValues[id] === value)
                return;
            const next = Object.assign({}, d.tempValues);
            next[id] = value;
            d.tempValues = next;
        }
    }

    FileView {
        id: stat

        path: "/proc/stat"
        onLoaded: {
            const sample = Logic.parseCpuStat(stat.text());
            if (sample === null) {
                d.cpuStatus = "error";
                d.setError("cpu", "cannot parse /proc/stat");
                return;
            }
            const cores = Logic.parseCoreStat(stat.text());
            d.coreUsage = Logic.coreUsage(d.coreSample, cores);
            d.coreSample = cores;
            const usage = Logic.cpuUsage(d.cpuSample, sample);
            d.cpuSample = sample;
            if (usage !== null) {
                d.cpuUsage = usage;
                d.pushHistory("cpu", usage);
                d.cpuStatus = "ready";
                d.clearError("cpu");
            }
        }
        onLoadFailed: error => {
            d.cpuStatus = "error";
            d.setError("cpu", `cannot read /proc/stat (${FileViewError.toString(error)})`);
        }
    }

    FileView {
        id: meminfo

        path: "/proc/meminfo"
        onLoaded: {
            const memory = Logic.parseMeminfo(meminfo.text());
            if (memory === null) {
                d.memoryStatus = "error";
                d.setError("memory", "cannot parse /proc/meminfo");
                return;
            }
            d.memory = memory;
            d.pushHistory("memory", memory.usedPercent);
            d.memoryStatus = "ready";
            d.clearError("memory");
        }
        onLoadFailed: error => {
            d.memoryStatus = "error";
            d.setError("memory", `cannot read /proc/meminfo (${FileViewError.toString(error)})`);
        }
    }

    Timer {
        interval: root.interval
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            d.polls++;
            stat.reload();
            meminfo.reload();
        }
    }

    CommandRunner {
        id: gpu

        label: "nvidia-smi"
        command: ["nvidia-smi", `--query-gpu=${Logic.GPU_QUERY}`, "--format=csv,noheader,nounits"]
        timeoutMs: 4000
        onStatusChanged: {
            if (gpu.status === "unavailable") {
                d.gpuStatus = "unavailable";
                d.gpus = [];
            }
        }
        onFinished: result => {
            const gpus = result.outcome === "ok" ? Logic.parseNvidiaSmi(result.stdout) : [];
            if (gpus.length === 0) {
                d.gpuFailures++;
                d.gpuStatus = "error";
                d.gpus = [];
                return;
            }
            d.gpuFailures = 0;
            d.gpus = gpus;
            d.pushHistory("gpu", Logic.gpuPercent(gpus));
            d.gpuStatus = "ready";
        }
    }

    Timer {
        // Backoff after failures (DESIGN_PATTERNS.md §9).
        interval: Command.nextDelay(root.slowInterval, d.gpuFailures, 300000)
        running: root.active && d.gpuStatus !== "unavailable"
        repeat: true
        triggeredOnStart: true
        onTriggered: gpu.run()
    }

    CommandRunner {
        id: discovery

        label: "hwmon discovery"
        command: ["sh", "-c", Logic.HWMON_SCRIPT]
        timeoutMs: 4000
        onFinished: result => {
            d.discovered = true;
            const sensors = result.outcome === "ok" ? Logic.selectSensors(Logic.parseHwmonListing(result.stdout)) : [];
            d.sensors = sensors;
            d.fanList = result.outcome === "ok" ? Logic.parseFans(result.stdout) : [];
            d.temperatureStatus = sensors.length > 0 ? "ready" : "unavailable";
            console.info(log, `temperature sensors: ${sensors.length > 0 ? sensors.map(s => `${s.id} (${s.inputPath})`).join(", ") : "none"}`);
        }
    }

    Instantiator {
        model: d.sensors

        delegate: FileView {
            id: sensorFile

            required property var modelData

            path: sensorFile.modelData.inputPath

            Component.onCompleted: d.readSensors.connect(sensorFile.reload)
            Component.onDestruction: d.readSensors.disconnect(sensorFile.reload)

            onLoaded: d.setTemp(sensorFile.modelData.id, Logic.parseMilliCelsius(sensorFile.text()))
            onLoadFailed: d.setTemp(sensorFile.modelData.id, null)
        }
    }

    Instantiator {
        model: d.fanList

        delegate: FileView {
            id: fanFile

            required property var modelData

            path: fanFile.modelData.inputPath
            printErrors: false

            Component.onCompleted: d.readSensors.connect(fanFile.reload)
            Component.onDestruction: d.readSensors.disconnect(fanFile.reload)

            onLoaded: d.setFan(fanFile.modelData.id, Logic.parseRpm(fanFile.text()))
            onLoadFailed: d.setFan(fanFile.modelData.id, null)
        }
    }

    Timer {
        interval: root.slowInterval
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!d.discovered) {
                if (discovery.status !== "running")
                    discovery.run();
                return;
            }
            d.readSensors();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.system"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "metrics"

        function snapshot(): string {
            return JSON.stringify({
                active: root.active,
                consumers: Object.keys(d.consumers).length,
                polls: d.polls,
                cpu: { status: root.cpuStatus, usage: root.cpuUsage, cores: root.coreUsage },
                fans: root.fans,
                memory: { status: root.memoryStatus, value: root.memory },
                gpu: { status: root.gpuStatus, gpus: root.gpus },
                temperatures: { status: root.temperatureStatus, sensors: root.temperatures }
            });
        }

        function acquire(key: string): string {
            root.acquire(`ipc:${key}`);
            return "ok";
        }

        function release(key: string): string {
            root.release(`ipc:${key}`);
            return "ok";
        }
    }
}
