import QtQuick
import QtTest
import "../../../services/theme/iconOverrideLogic.js" as Logic

TestCase {
    name: "IconOverrideLogic"

    function test_nameOf() {
        compare(Logic.nameOf("volume-muted.svg"), "volume-muted");
        for (const bad of ["Volume.svg", "../x.svg", "x.png", ".svg", "a b.svg", ""])
            compare(Logic.nameOf(bad), "", bad);
    }

    function test_problem() {
        compare(Logic.problem('<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg"><path d="M0 0"/></svg>'), "");
        compare(Logic.problem('<svg><linearGradient id="a"/><path fill="url(#a)"/><use href="#b"/><use xlink:href=\'#b\'/></svg>'), "");
        for (const bad of ["", "text", "<svg><script/></svg>", '<!DOCTYPE svg [<!ENTITY a "b">]><svg/>',
                '<svg><image href="file:///etc/x.png"/></svg>', '<svg><image xlink:href="http://x/y"/></svg>',
                "<svg><path fill=\"url('http://x')\"/></svg>", "<svg>" + "x".repeat(Logic.MAX_CHARS) + "</svg>"])
            verify(Logic.problem(bad) !== "", bad.slice(0, 60));
    }

    function test_usesCustom() {
        verify(Logic.usesCustom("a", true, true, []));
        verify(!Logic.usesCustom("a", false, true, []));
        verify(!Logic.usesCustom("a", true, false, []));
        verify(!Logic.usesCustom("a", true, true, ["a"]));
    }

    function test_importPath() {
        compare(Logic.importPath("/home/u/a.svg", "/home/u"), "/home/u/a.svg");
        compare(Logic.importPath("  ~/Iconos/b.SVG ", "/home/u/"), "/home/u/Iconos/b.SVG");
        compare(Logic.importPath("relative.svg", "/home/u"), "");
        compare(Logic.importPath("/home/u/a.png", "/home/u"), "");
        compare(Logic.importPath("/home/u/a\nb.svg", "/home/u"), "");
        compare(Logic.importPath("~/a.svg", ""), "");
    }

    function test_problemKey() {
        compare(Logic.problemKey(Logic.problem("x".repeat(Logic.MAX_CHARS + 1))), "settings.icons.error.large");
        compare(Logic.problemKey(Logic.problem("hello")), "settings.icons.error.notSvg");
        compare(Logic.problemKey(Logic.problem("<svg><script>x</script></svg>")), "settings.icons.error.script");
        compare(Logic.problemKey(Logic.problem('<svg><image href="/etc/x.png"/></svg>')), "settings.icons.error.external");
    }
}
