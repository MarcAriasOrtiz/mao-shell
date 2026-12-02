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
}
