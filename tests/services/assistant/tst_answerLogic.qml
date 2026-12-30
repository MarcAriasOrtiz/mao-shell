import QtQuick
import QtTest
import "../../../services/assistant/answerLogic.js" as Logic

TestCase {
    name: "AnswerLogic"

    function test_blocks() {
        compare(Logic.blocks("Hi\n\n```js\nlet a = 1;\n\nb\n```\nEnd\n"), [
            { kind: "text", text: "Hi", lang: "" },
            { kind: "code", text: "let a = 1;\n\nb", lang: "js" },
            { kind: "text", text: "End", lang: "" }
        ]);
        compare(Logic.blocks(""), []);
        // Still being written.
        compare(Logic.blocks("a\n```sh\nls"), [{ kind: "text", text: "a", lang: "" }, { kind: "code", text: "ls", lang: "sh" }]);
        // A longer fence holds shorter ones, and other marks are only text.
        compare(Logic.blocks("````\n```\nx\n```\n````"), [{ kind: "code", text: "```\nx\n```", lang: "" }]);
        compare(Logic.blocks("~~~\n```\n~~~"), [{ kind: "code", text: "```", lang: "" }]);
        compare(Logic.blocks("use ```x``` here").length, 1);
        compare(Logic.blocks("use ```x``` here")[0].kind, "text");
    }

    function test_safeMarkdown() {
        // Nothing is fetched and no HTML is read.
        compare(Logic.safeMarkdown("![x](http://a/b.png) <img src='http://a'>"), "[x](http://a/b.png) &lt;img src='http://a'>");
        compare(Logic.safeMarkdown("a ![x][r]"), "a [x][r]");
        compare(Logic.safeMarkdown("**b** `a<b ![x]` 1 < 2!"), "**b** `a<b ![x]` 1 &lt; 2!");
    }

    function test_recoloured() {
        compare(Logic.recoloured("<a><span style=\" color:#0000ff;\">g</span></a>", "#ff3348"), "<a><span style=\" color:#ff3348;\">g</span></a>");
        compare(Logic.recoloured("<span style=\" font-family:'monospace'; font-size:9pt;\">", "#ff3348"), "<span style=\" color:#ff3348; font-size:9pt;\">");
        compare(Logic.recoloured("<span style=\" font-family:'Any Mono'; font-size:9pt;\">", "#ff3348"), "<span style=\"  font-size:9pt;\">");
    }

    function test_isWebLink() {
        verify(Logic.isWebLink("https://example.com/a?b=c"));
        for (const url of ["file:///etc/passwd", "javascript:alert(1)", "https://a b", "", "-x", "mailto:a@b"])
            verify(!Logic.isWebLink(url), url);
    }
}
