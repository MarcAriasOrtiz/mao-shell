import QtQuick
import QtTest
import "../../core/commandLogic.js" as Logic

TestCase {
    name: "CommandLogic"

    function test_validCommands() {
        compare(Logic.validateCommand(["echo", "hello"]), "");
        compare(Logic.validateCommand(["/usr/bin/nvidia-smi", "--query-gpu=name"]), "");
        compare(Logic.validateCommand(["yay", "-Qua"]), "");
        // Arguments are never interpreted by a shell, so these are plain data.
        compare(Logic.validateCommand(["echo", "$(rm -rf ~); `x` | y"]), "");
    }

    function test_invalidCommands() {
        verify(Logic.validateCommand([]) !== "");
        verify(Logic.validateCommand("echo hello") !== "");
        verify(Logic.validateCommand(null) !== "");
        verify(Logic.validateCommand([""]) !== "");
        verify(Logic.validateCommand(["echo hello"]) !== "");
        verify(Logic.validateCommand(["echo", 3]) !== "");
        verify(Logic.validateCommand(["echo", "a\0b"]) !== "");
        verify(Logic.validateCommand(["../relative"]) !== "");
        verify(Logic.validateCommand(["bin/tool"]) !== "");
        verify(Logic.validateCommand(["/usr/../tmp/tool"]) !== "");
        verify(Logic.validateCommand(["echo", "x".repeat(5000)]) !== "");
        verify(Logic.validateCommand(new Array(65).fill("a")) !== "");
    }

    function test_outcome() {
        compare(Logic.outcome({ exitCode: 0, exitStatus: 0 }), "ok");
        compare(Logic.outcome({ exitCode: 3, exitStatus: 0 }), "failed");
        compare(Logic.outcome({ exitCode: 0, exitStatus: 1 }), "failed");
        compare(Logic.outcome({ exitCode: 15, exitStatus: 1, timedOut: true }), "timeout");
        compare(Logic.outcome({ exitCode: 15, exitStatus: 1, cancelled: true }), "cancelled");
        compare(Logic.outcome({ exitCode: 9, exitStatus: 1, timedOut: true, cancelled: true }), "timeout");
    }

    function test_excerpt() {
        compare(Logic.excerpt("  boom\n", 0), "boom");
        compare(Logic.excerpt("a\n  b\nc", 0), "a | b | c");
        compare(Logic.excerpt(undefined, 0), "");
        const long = Logic.excerpt("x".repeat(1000), 10);
        compare(long.length, 10);
        verify(long.endsWith("…"));
        compare(Logic.excerpt("x".repeat(1000), 0).length, 300);
    }

    function test_bounded() {
        compare(Logic.bounded("abc", 10), { text: "abc", truncated: false });
        compare(Logic.bounded("abcdef", 3), { text: "abc", truncated: true });
        compare(Logic.bounded(null, 3), { text: "", truncated: false });
    }

    function test_nextDelay() {
        compare(Logic.nextDelay(2000, 0, 60000), 2000);
        compare(Logic.nextDelay(2000, 1, 60000), 4000);
        compare(Logic.nextDelay(2000, 3, 60000), 16000);
        compare(Logic.nextDelay(2000, 10, 60000), 60000);
        compare(Logic.nextDelay(2000, 1000, 60000), 60000);
        compare(Logic.nextDelay(2000, -1, 60000), 2000);
        compare(Logic.nextDelay(2000, NaN, 60000), 2000);
        // A cap below the base never shortens the base interval.
        compare(Logic.nextDelay(2000, 2, 1000), 2000);
    }

    function test_clampInterval() {
        compare(Logic.clampInterval(2000, 500, 60000, 2000), 2000);
        compare(Logic.clampInterval(10, 500, 60000, 2000), 500);
        compare(Logic.clampInterval(1e9, 500, 60000, 2000), 60000);
        compare(Logic.clampInterval("2000", 500, 60000, 2000), 2000);
        compare(Logic.clampInterval(NaN, 500, 60000, 1234), 1234);
        compare(Logic.clampInterval(1500.6, 500, 60000, 2000), 1501);
    }
}
