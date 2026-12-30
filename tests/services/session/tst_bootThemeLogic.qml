import QtTest
import "../../../services/session/bootThemeLogic.js" as Logic
import "../../../services/theme/themeLogic.js" as Theme

TestCase {
    name: "BootThemeLogic"

    function test_size() {
        compare(Logic.size([{ mode: "1920x1080@60.00Hz" }, { mode: "3440x1440@59.97Hz" }, { mode: "3840x2160@60.00Hz", disabled: true }]), { width: 3440, height: 1440 });
        compare(Logic.size([{ mode: "" }]), { width: 1920, height: 1080 });
        compare(Logic.size(null), { width: 1920, height: 1080 });
    }

    function test_text() {
        const look = { palette: Theme.FALLBACK_PALETTE, highContrast: false, opacity: 0.8000001, blur: true, size: { width: 1920, height: 1080 }, background: "/a b=c.png" };
        const lines = Logic.text(look).split("\n");
        compare(lines.length, 10);
        verify(/^surface=#[0-9A-Fa-f]{6}$/.test(lines[1]), lines[1]);
        compare(lines.slice(5), ["opacity=0.8", "blur=true", "width=1920", "height=1080", "background=/a b=c.png"]);
        look.background = "/a\nsurface=x";
        compare(Logic.text(look).split("\n").pop(), "background=");
    }

    function test_status() {
        compare(Logic.status("applied\n"), "applied");
        compare(Logic.status("boom"), "error");
    }

    function test_command() {
        // The look is an argument, never part of the shell's text.
        const command = Logic.terminalCommand("/x/s.sh", "apply", "a=$(b)", "close");
        verify(!command[2].includes("$(b)"));
        compare(command.slice(4), ["/x/s.sh", "apply", "a=$(b)", "close"]);
    }
}
