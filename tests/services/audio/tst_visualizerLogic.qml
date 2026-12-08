import QtQuick
import QtTest
import "../../../services/audio/visualizerLogic.js" as Logic

// cava's configuration and output (P5-011).
TestCase {
    name: "VisualizerLogic"

    function frame(value) {
        return new Array(Logic.BARS).fill(value).join(";") + ";";
    }

    function test_parseFrame() {
        const values = Logic.parseFrame(frame(500));
        compare(values.length, Logic.BARS);
        compare(values[0], 0.5);
        compare(Logic.parseFrame(frame(2000))[3], 1);
        compare(Logic.parseFrame("1;2;3;"), null);
        compare(Logic.parseFrame(frame("x")), null);
        compare(Logic.parseFrame(""), null);
        compare(Logic.parseFrame(null), null);
    }

    function test_config() {
        const text = Logic.config(150, 40);
        verify(text.includes(`bars = ${Logic.BARS}`));
        verify(text.includes("sensitivity = 150"));
        verify(text.includes("noise_reduction = 40"));
        verify(text.includes("method = pipewire"));
        verify(text.includes("data_format = ascii"));
        verify(Logic.config(9999, -5).includes("sensitivity = 300"));
        verify(Logic.config("x", "y").includes("noise_reduction = 77"));
    }

    function test_command() {
        const cmd = Logic.command("cfg", "/run/user/1/mao-shell/cava.conf");
        compare(cmd.slice(0, 2), ["sh", "-c"]);
        compare(cmd.slice(3), ["sh", "cfg", "/run/user/1/mao-shell/cava.conf"]);
    }

    function test_gain() {
        // A quiet frame is lifted to the top.
        const a = Logic.gain([0.2, 0.1, 0], 0);
        compare(a.peak, 0.2);
        compare(a.values[0], 1);
        compare(a.values[2], 0);
        verify(a.values[1] > 0.5 && a.values[1] < 1);
        // The peak falls slowly after a loud frame, never below the floor.
        const b = Logic.gain([0.1], 1, 0.9);
        compare(b.peak, 0.9);
        compare(Logic.gain([0], 0.1).peak, 0.15);
        compare(Logic.gain([0.05], 0, 0.98, 0.5).values[0], Math.pow(0.1, 0.8));
        // Bad input.
        compare(Logic.gain(null, 0).values, []);
    }
}
