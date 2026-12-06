import QtQuick
import QtTest
import "../../../services/files/recentLogic.js" as Logic

TestCase {
    name: "RecentLogic"

    readonly property string xbel: `<?xml version="1.0" encoding="UTF-8"?>
<xbel version="1.0" xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks">
  <bookmark href="file:///home/u/Documentos/informe%20final.pdf" added="2026-12-01T10:00:00Z" modified="2026-12-01T10:00:00Z" visited="2026-12-03T09:00:00Z">
    <info><metadata owner="http://freedesktop.org"><mime:mime-type type="application/pdf"/></metadata></info>
  </bookmark>
  <bookmark href="file:///home/u/notas.txt" added="2026-12-02T10:00:00Z" modified="2026-12-04T10:00:00Z" visited="2026-12-02T10:00:00Z"/>
  <bookmark href="https://example.com/x" added="2026-12-05T10:00:00Z" modified="2026-12-05T10:00:00Z" visited="2026-12-05T10:00:00Z"/>
  <bookmark href="file://otherhost/home/u/a.txt" modified="2026-12-05T10:00:00Z"/>
  <bookmark href="file:///home/u/Tom%26Jerry%20%24(touch%20PWNED).odt" modified="2026-11-30T10:00:00Z"/>
  <bookmark href="file:///home/u/bad%ZZ.txt" modified="2026-12-05T10:00:00Z"/>
  <bookmark href="file:///home/u/line%0Abreak.txt" modified="2026-12-05T10:00:00Z"/>
  <bookmark href="file:///home/u/notas.txt" modified="2026-11-01T10:00:00Z"/>
  <bookmark href="file:///srv/a&amp;b.txt" modified="2026-11-29T10:00:00Z"/>
</xbel>`

    function test_parse() {
        const items = Logic.parse(xbel, 10);
        compare(items.map(i => i.path), ["/home/u/notas.txt", "/home/u/Documentos/informe final.pdf",
            "/home/u/Tom&Jerry $(touch PWNED).odt", "/srv/a&b.txt"]);
        // The newest of the dates, and duplicates keep the newest.
        compare(items[0].time, Date.parse("2026-12-04T10:00:00Z"));
        compare(items[1].time, Date.parse("2026-12-03T09:00:00Z"));
        compare(Logic.parse(xbel, 2).length, 2);
        compare(Logic.parse("", 10), []);
        compare(Logic.parse("<xbel><bookmark", 10), []);
    }

    function test_pathFromUri() {
        compare(Logic.pathFromUri("file:///a/b%20c"), "/a/b c");
        compare(Logic.pathFromUri("file://localhost/a"), "/a");
        compare(Logic.pathFromUri("file://host/a"), "");
        compare(Logic.pathFromUri("smb://x/a"), "");
        compare(Logic.pathFromUri("file:///a%00b"), "");
    }

    function test_entry() {
        compare(Logic.entry({ path: "/home/u/Doc/a.txt", time: 1 }, "/home/u"),
            { path: "/home/u/Doc/a.txt", name: "a.txt", dir: "~/Doc", folder: "/home/u/Doc", time: 1 });
        compare(Logic.entry({ path: "/home/u/a.txt", time: 1 }, "/home/u/").dir, "~");
        compare(Logic.entry({ path: "/home/user2/a.txt", time: 1 }, "/home/u").dir, "/home/user2");
        compare(Logic.entry({ path: "/a.txt", time: 1 }, "/home/u").folder, "/");
    }

    function test_existing() {
        const s = Logic.parseExisting("/a\u0000/b c\u0000");
        verify(s.has("/a") && s.has("/b c"));
        compare(s.size, 2);
    }
}
