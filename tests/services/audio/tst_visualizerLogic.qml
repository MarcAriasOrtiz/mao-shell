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
}
