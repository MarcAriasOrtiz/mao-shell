import QtQuick
import QtTest
import "../../../services/files/trashLogic.js" as Logic

TestCase {
    name: "TrashLogic"

    function test_trashDir() {
        compare(Logic.trashDir("/home/u/.local/share", "/home/u"), "/home/u/.local/share/Trash");
        compare(Logic.trashDir("", "/home/u/"), "/home/u/.local/share/Trash");
        compare(Logic.trashDir("relative", "/home/u"), "");
        compare(Logic.trashDir("", ""), "");
    }

    function test_names() {
        verify(Logic.validName("a b.txt"));
        verify(Logic.validName("$(touch PWNED)"));
        verify(Logic.validName("-rf"));
        verify(!Logic.validName(""));
        verify(!Logic.validName("."));
        verify(!Logic.validName(".."));
        verify(!Logic.validName("../x"));
        verify(!Logic.validName("a/b"));
    }

    function test_originalPath() {
        compare(Logic.originalPath("/home/u/Mis%20cosas/a%26b.txt"), "/home/u/Mis cosas/a&b.txt");
        compare(Logic.originalPath("/home/u/dir/"), "/home/u/dir");
        compare(Logic.originalPath("relative/a"), "");
        compare(Logic.originalPath("/home/u/../etc/passwd"), "");
        compare(Logic.originalPath("/a%0Ab"), "");
        compare(Logic.originalPath("/a%ZZ"), "");
        compare(Logic.originalPath("/"), "");
    }

    function test_encodedName() {
        compare(Logic.encodedName("a b(1).txt"), "a%20b%281%29.txt");
        compare(Logic.encodedName("ñ"), "%C3%B1");
    }

    function test_parseList() {
        const out = "old.txt\u0000f\u0000/home/u/old.txt\u00002026-11-01T10:00:00\u0000"
            + "carpeta\u0000d\u0000/home/u/Mis%20cosas/carpeta\u00002026-12-01T10:00:00\u0000"
            + "../evil\u0000f\u0000/x\u00002026-12-02T10:00:00\u0000"
            + "nodate\u0000f\u0000relative\u0000\u0000";
        const items = Logic.parseList(out, 10);
        compare(items.map(i => i.name), ["carpeta", "old.txt", "nodate"]);
        compare(items[0], { name: "carpeta", dir: true, path: "/home/u/Mis cosas/carpeta", deleted: Date.parse("2026-12-01T10:00:00") });
        compare(items[2].path, "");
        compare(items[2].deleted, 0);
        compare(Logic.parseList(out, 1).length, 1);
        compare(Logic.parseList("", 10), []);
    }

    function test_errors() {
        compare(Logic.errorFor(0), "");
        compare(Logic.errorFor(4), "files.trash.error.exists");
        compare(Logic.errorFor(5), "files.trash.error.notFound");
        compare(Logic.errorFor(1), "files.trash.error.failed");
    }

    function test_scriptsStayInTheTrash() {
        // Every item script refuses names with "/" and ".." first, and works
        // only on a ".../Trash" directory.
        for (const s of [Logic.RESTORE_SCRIPT, Logic.DELETE_SCRIPT]) {
            verify(s.indexOf('case "$n" in ""|.|..|*/*) exit 5;; esac') > 0);
            verify(s.indexOf('/*/Trash) ;; *) exit 5') > 0);
        }
        verify(Logic.EMPTY_SCRIPT.indexOf('/*/Trash) ;; *) exit 5') > 0);
        verify(Logic.RESTORE_SCRIPT.indexOf("mv -n --") > 0);
    }
}
