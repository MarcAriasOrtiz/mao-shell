import QtQuick
import QtTest
import "../../../services/files/fileSearchLogic.js" as Logic

TestCase {
    name: "FileSearchLogic"

    function test_query() {
        compare(Logic.query("f notes"), "notes");
        compare(Logic.query("f   a b "), "a b");
        compare(Logic.query("f"), null);
        compare(Logic.query("firefox"), null);
    }

    function test_patterns() {
        compare(Logic.patterns("notes"), { test: "-iname", substring: "*notes*", fuzzy: "*n*o*t*e*s*" });
        compare(Logic.patterns("hypr/conf").test, "-ipath");
        compare(Logic.patterns("a b").fuzzy, "*a*b*");
        compare(Logic.patterns("x"), null);
        compare(Logic.patterns("x".repeat(129)), null);
        compare(Logic.patterns("a\nb"), null);
    }

    // Glob characters and shell text in a query stay literal.
    function test_hostileQueries() {
        compare(Logic.patterns("*[x]?").substring, "*\\*\\[x\\]\\?*");
        compare(Logic.patterns("a\\b").substring, "*a\\\\b*");
        compare(Logic.patterns("$(reboot)").substring, "*$(reboot)*");
        compare(Logic.patterns("-delete").substring, "*-delete*");
        compare(Logic.patterns("'; rm -rf ~").substring, "*'; rm -rf ~*");
        // The script never contains the query: it is only an argument.
        verify(!Logic.SCRIPT.includes("reboot"));
    }

    function test_parse() {
        const out = "sfDocs/notes.txt\u0000sd.config\u0000ffDocs/new\nline.txt\u0000slDocs/$(reboot)\u0000xfbad\u0000s\u0000\u0000szweird";
        const entries = Logic.parse(out);
        compare(entries.length, 5);
        compare(entries[0], { path: "Docs/notes.txt", name: "notes.txt", dir: "Docs", kind: "f", substring: true });
        compare(entries[1], { path: ".config", name: ".config", dir: "", kind: "d", substring: true });
        compare(entries[2].name, "new\nline.txt");
        compare(entries[2].substring, false);
        compare(entries[3].name, "$(reboot)");
        compare(entries[4].kind, "o");
        compare(Logic.parse(""), []);
    }

    function test_rank() {
        const entries = Logic.parse(["ffa/b/n-o-t-e-s", "sfdeep/dir/notes", "sfnotes", "sfa/my-notes.txt", "sfnotes/x.txt", "sfa/notes.md"].join("\u0000"));
        compare(Logic.rank(entries, "notes", 10).map(e => e.path), ["notes", "deep/dir/notes", "a/notes.md", "a/my-notes.txt", "notes/x.txt", "a/b/n-o-t-e-s"]);
        compare(Logic.rank(entries, "notes", 2).length, 2);
    }

    function test_displayDir() {
        compare(Logic.displayDir(""), "~");
        compare(Logic.displayDir("Docs/sub"), "~/Docs/sub");
    }
}
