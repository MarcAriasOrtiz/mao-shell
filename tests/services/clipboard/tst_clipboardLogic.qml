import QtQuick
import QtTest
import "../../../services/clipboard/clipboardLogic.js" as Logic

TestCase {
    name: "ClipboardLogic"

    function test_parseList() {
        const items = Logic.parseList("12\thola mundo\n11\t[[ binary data 12 KiB png 800x600 ]]\nbad line\nx\tnot an id\n10\t$(reboot) \u001b[31m\n\n");
        compare(items.length, 3);
        compare(items[0], { id: "12", text: "hola mundo", image: null });
        compare(items[1], { id: "11", text: "", image: { size: "12 KiB", format: "png", width: 800, height: 600 } });
        compare(items[2].text, "$(reboot) \u001b[31m");
        compare(Logic.parseList(""), []);
        const many = Array.from({ length: 300 }, (_, i) => `${i + 1}\tx`).join("\n");
        compare(Logic.parseList(many).length, Logic.MAX_SHOWN);
    }

    function test_filter() {
        const items = Logic.parseList("3\tContraseña del wifi\n2\t[[ binary data 1 KiB jpeg 10x10 ]]\n1\tcafé con leche");
        compare(Logic.filter(items, "cafe", ["imagen"]).map(i => i.id), ["1"]);
        compare(Logic.filter(items, "IMAGEN", ["imagen"]).map(i => i.id), ["2"]);
        compare(Logic.filter(items, "jpeg", ["imagen"]).map(i => i.id), ["2"]);
        compare(Logic.filter(items, "", []).length, 3);
        compare(Logic.filter(items, "zzz", []).length, 0);
    }

    function test_ids() {
        verify(Logic.validId("123"));
        verify(!Logic.validId("1; rm -rf ~"));
        verify(!Logic.validId("-1"));
        verify(!Logic.validId(""));
        verify(!Logic.validId("12345678901"));
    }

    function test_query() {
        compare(Logic.query("v hola"), "hola");
        compare(Logic.query("v "), "");
        compare(Logic.query("v"), null);
        compare(Logic.query("vlc"), null);
    }

    function test_limits() {
        compare(Logic.maxItems(750), 750);
        compare(Logic.maxItems(1), 10);
        compare(Logic.maxItems(1e9), 5000);
        compare(Logic.maxItems("x"), 750);
        compare(Logic.watcher("image", "/run/marks", "/tmp/db", 100), ["wl-paste", "--type", "image", "--watch", "sh", "-c", Logic.STORE_SCRIPT, "sh", "/run/marks", "/tmp/db", "100"]);
    }

    // Contents and ids only reach the scripts as arguments.
    function test_scripts() {
        for (const s of [Logic.COPY_SCRIPT, Logic.DELETE_SCRIPT, Logic.PREVIEW_SCRIPT]) {
            verify(s.includes('"$1"'));
            verify(s.includes('"$2"'));
        }
    }
}
