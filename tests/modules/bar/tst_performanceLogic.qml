import QtQuick
import QtTest
import "../../../modules/bar/widgets/performanceLogic.js" as Logic

TestCase {
    name: "PerformanceLogic"

    readonly property var all: ({ cpu: true, memory: true, gpu: true })

    function test_indicators() {
        const gpus = [{ utilization: null }, { utilization: 12.4 }, { utilization: 80 }];
        compare(Logic.indicators(all, 33.6, { usedPercent: 50.2 }, gpus).map(i => `${i.name}${i.percent}`), ["cpu34", "memory50", "gpu80"]);
        compare(Logic.indicators({ cpu: false, memory: true, gpu: false }, 1, { usedPercent: 2 }, gpus).map(i => i.name), ["memory"]);
        compare(Logic.indicators(all, null, null, []), []);
        compare(Logic.indicators(all, 0, null, [{ utilization: null }]).map(i => i.percent), [0]);
    }

    function test_formats() {
        const en = Qt.locale("en_US");
        compare(Logic.gib(8388608, "kib", en), "8.0 GiB");
        compare(Logic.gib(1536, "mib", en), "1.5 GiB");
        compare(Logic.celsius(53.84), "54 °C");
        compare(Logic.celsius(null), "");
        compare(Logic.temperature([{ kind: "disk", celsius: 1 }, { kind: "cpu", celsius: null }, { kind: "cpu", celsius: 40 }], "cpu"), 40);
        compare(Logic.temperature([], "cpu"), null);
    }
}
