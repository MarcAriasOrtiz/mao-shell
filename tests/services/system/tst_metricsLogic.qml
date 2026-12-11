import QtQuick
import QtTest
import "../../../services/system/metricsLogic.js" as Logic

TestCase {
    name: "MetricsLogic"

    // Captured on the target machine (i5, 12 threads), 2026-12-01.
    readonly property string stat1: "cpu  5923225 30163 1132569 37224647 23366 338994 138423 0 0 0\ncpu0 492050 1784 94694 3053805 2040 25990 27527 0 0 0\nintr 1 2 3\n"
    readonly property string stat2: "cpu  5923825 30163 1132769 37225847 23366 338994 138423 0 0 0\ncpu0 492100 1784 94700 3053900 2040 25990 27527 0 0 0\n"
    readonly property string meminfo: "MemTotal:       32773632 kB\nMemFree:         7712976 kB\nMemAvailable:   24071104 kB\nBuffers:          123 kB\n"
    readonly property string smi: "0, NVIDIA GeForce RTX 3060 Ti, 45, 1628, 8192, 55.31, 30\n"
    readonly property string hwmon: [
        "/sys/class/hwmon/hwmon0/name:acpitz",
        "/sys/class/hwmon/hwmon1/name:nvme",
        "/sys/class/hwmon/hwmon2/name:gigabyte_wmi",
        "/sys/class/hwmon/hwmon3/name:coretemp",
        "/sys/class/hwmon/hwmon1/temp1_label:Composite",
        "/sys/class/hwmon/hwmon1/temp2_label:Sensor 1",
        "/sys/class/hwmon/hwmon3/temp1_label:Package id 0",
        "/sys/class/hwmon/hwmon3/temp2_label:Core 0",
        "/sys/class/hwmon/hwmon0/temp1_input:16800",
        "/sys/class/hwmon/hwmon1/temp1_input:33850",
        "/sys/class/hwmon/hwmon1/temp2_input:33850",
        "/sys/class/hwmon/hwmon2/temp1_input:31000",
        "/sys/class/hwmon/hwmon3/temp1_input:52000",
        "/sys/class/hwmon/hwmon3/temp2_input:44000"
    ].join("\n")

    function test_cpuStat() {
        const a = Logic.parseCpuStat(stat1);
        compare(a.idle, 37224647 + 23366);
        compare(a.total, 5923225 + 30163 + 1132569 + 37224647 + 23366 + 338994 + 138423);
        const b = Logic.parseCpuStat(stat2);
        // 800 busy jiffies of 2000.
        compare(Logic.cpuUsage(a, b), 40);
        compare(Logic.cpuUsage(null, b), null);
        compare(Logic.cpuUsage(b, a), null);
        compare(Logic.cpuUsage(a, a), null);
        compare(Logic.parseCpuStat(""), null);
        compare(Logic.parseCpuStat("cpu0 1 2 3 4"), null);
        compare(Logic.parseCpuStat("cpu  1 x 3 4"), null);
        compare(Logic.parseCpuStat(undefined), null);
    }

    function test_cores() {
        const a = Logic.parseCoreStat(stat1);
        compare(Object.keys(a), ["0"]);
        // 56 busy jiffies of 151.
        compare(Logic.coreUsage(a, Logic.parseCoreStat(stat2)), [{ core: 0, usage: 37.1 }]);
        compare(Logic.coreUsage(null, a), []);
        // A core that comes online has no previous sample yet.
        compare(Logic.coreUsage(a, Logic.parseCoreStat(stat2 + "cpu10 1 2 3 4\ncpu2 x\n")).length, 1);
        compare(Logic.parseCoreStat(undefined), {});
    }

    function test_fans() {
        const text = ["/sys/class/hwmon/hwmon10/fan1_input:700", "/sys/class/hwmon/hwmon2/fan2_input:0", "/sys/class/hwmon/hwmon2/fan1_label:cpu_fan",
            "/sys/class/hwmon/hwmon2/fan1_input:1200", "/sys/class/hwmon/hwmon2/fan3_label:lonely", "/etc/fan1_input:5"].join("\n");
        compare(Logic.parseFans(text).map(f => `${f.label}:${f.inputPath}`), ["cpu_fan:/sys/class/hwmon/hwmon2/fan1_input", ":/sys/class/hwmon/hwmon2/fan2_input", ":/sys/class/hwmon/hwmon10/fan1_input"]);
        compare(Logic.parseFans(hwmon), []);
        compare(Logic.parseRpm("1200\n"), 1200);
        compare(Logic.parseRpm("-1"), null);
        compare(Logic.parseRpm(""), null);
    }

    function test_meminfo() {
        const m = Logic.parseMeminfo(meminfo);
        compare(m.totalKb, 32773632);
        compare(m.availableKb, 24071104);
        compare(m.usedKb, 32773632 - 24071104);
        compare(m.usedPercent, 26.6);
        compare(Logic.parseMeminfo("MemTotal: 100 kB\n"), null);
        compare(Logic.parseMeminfo("MemTotal: 100 kB\nMemAvailable: 200 kB\n"), null);
        compare(Logic.parseMeminfo(""), null);
    }

    function test_nvidiaSmi() {
        compare(Logic.parseNvidiaSmi(smi), [{ index: 0, name: "NVIDIA GeForce RTX 3060 Ti", utilization: 45, memoryUsedMiB: 1628, memoryTotalMiB: 8192, temperature: 55.31, fanPercent: 30 }]);
        const two = Logic.parseNvidiaSmi("0, A, 1, 2, 3, 40, 0\n1, B, [N/A], 2, 3, [Not Supported], [N/A]\n");
        compare(two.length, 2);
        compare(two[1].utilization, null);
        compare(two[1].temperature, null);
        compare(two[0].fanPercent, 0);
        compare(two[1].fanPercent, null);
        compare(Logic.parseNvidiaSmi("NVIDIA-SMI has failed because it couldn't communicate with the NVIDIA driver."), []);
        compare(Logic.parseNvidiaSmi("0, A, 1, 2"), []);
        compare(Logic.parseNvidiaSmi(""), []);
    }

    function test_hwmonListing() {
        const sensors = Logic.parseHwmonListing(hwmon);
        compare(sensors.length, 6);
        compare(sensors[0], { chip: "acpitz", index: 1, label: "", inputPath: "/sys/class/hwmon/hwmon0/temp1_input", celsius: 16.8 });
        const pkg = sensors.find(s => s.chip === "coretemp" && s.index === 1);
        compare(pkg.label, "Package id 0");
        compare(pkg.celsius, 52);
        compare(Logic.parseHwmonListing("garbage\n/etc/passwd:root"), []);
    }

    function test_selectSensors() {
        const selected = Logic.selectSensors(Logic.parseHwmonListing(hwmon));
        compare(selected, [
            { id: "cpu", kind: "cpu", label: "CPU", inputPath: "/sys/class/hwmon/hwmon3/temp1_input" },
            { id: "nvme0", kind: "disk", label: "NVMe", inputPath: "/sys/class/hwmon/hwmon1/temp1_input" }
        ]);
        // AMD CPU and GPU, two drives, no coretemp.
        const amd = [
            { chip: "k10temp", index: 1, label: "Tctl", inputPath: "/sys/class/hwmon/hwmon2/temp1_input" },
            { chip: "nvme", index: 1, label: "Composite", inputPath: "/sys/class/hwmon/hwmon3/temp1_input" },
            { chip: "nvme", index: 1, label: "Composite", inputPath: "/sys/class/hwmon/hwmon10/temp1_input" },
            { chip: "amdgpu", index: 1, label: "edge", inputPath: "/sys/class/hwmon/hwmon4/temp1_input" }
        ];
        compare(Logic.selectSensors(amd).map(s => `${s.id}:${s.label}`), ["cpu:CPU", "nvme0:NVMe 1", "nvme1:NVMe 2", "gpu:GPU"]);
        // Only ACPI: used as the CPU fallback.
        compare(Logic.selectSensors([{ chip: "acpitz", index: 1, label: "", inputPath: "/x/temp1_input" }])[0].id, "cpu");
        compare(Logic.selectSensors(null), []);
    }

    function test_milliCelsius() {
        compare(Logic.parseMilliCelsius("52000\n"), 52);
        compare(Logic.parseMilliCelsius("33850"), 33.9);
        compare(Logic.parseMilliCelsius("-5000"), -5);
        compare(Logic.parseMilliCelsius(""), null);
        compare(Logic.parseMilliCelsius("N/A"), null);
    }

    function test_pushHistory() {
        compare(Logic.pushHistory([], 12.345, 3), [12.3]);
        compare(Logic.pushHistory([1, 2, 3], 4, 3), [2, 3, 4]);
        compare(Logic.pushHistory([1], null, 3), [1]);
        compare(Logic.pushHistory([1], NaN, 3), [1]);
        compare(Logic.pushHistory(undefined, 150, 3), [100]);
        compare(Logic.pushHistory([], -5, 3), [0]);
        compare(Logic.pushHistory([1, 2], 3, 0).length, 3);
    }

    function test_gpuPercent() {
        compare(Logic.gpuPercent([{ utilization: 10 }, { utilization: 40 }]), 40);
        compare(Logic.gpuPercent([{ utilization: null }]), null);
        compare(Logic.gpuPercent(undefined), null);
    }
}
