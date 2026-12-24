import QtQuick
import QtTest
import "../../../modules/settings/keyboardDrawings.js" as Drawings

// Keyboard drawings (P5-029): every row 15 key widths across.
TestCase {
    name: "KeyboardDrawings"

    function test_rows() {
        for (const layout of ["us", "gb", "es", "latam", "fr", "de", "it", "pt"]) {
            const rows = Drawings.keys(Drawings.drawingOf(layout, ""));
            compare(rows.length, 5, layout);
            for (const row of rows)
                compare(row.reduce((n, k) => n + k.w, 0), 15, `${layout}: ${row.map(k => k.label).join(" ")}`);
        }
    }

    function test_labels() {
        const es = Drawings.drawingOf("es", "");
        verify(es.iso);
        compare(es.rows[2][9], "Ñ");
        compare(Drawings.drawingOf("fr", "").rows[1][0], "A");
        compare(Drawings.drawingOf("de", "").rows[1][5], "Z");
        verify(!Drawings.drawingOf("us", "").iso);
        compare(Drawings.drawingOf("es", "deadtilde"), null);
        compare(Drawings.drawingOf("xx", ""), null);
        compare(Drawings.keys(null), []);
    }
}
