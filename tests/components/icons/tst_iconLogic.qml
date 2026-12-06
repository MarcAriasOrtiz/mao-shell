import QtQuick
import QtTest
import "../../../components/icons/iconLogic.js" as Logic

TestCase {
    id: root

    name: "IconLogic"

    Image {
        id: image
    }

    function test_everyNameHasALoadableFile() {
        for (const name of Logic.NAMES) {
            image.source = Qt.resolvedUrl(`../../../assets/icons/${name}.svg`);
            compare(image.status, Image.Ready, name);
            compare(image.implicitWidth, 24, name);
        }
        verify(Logic.isName(Logic.FALLBACK));
        verify(!Logic.isName("../x"));
    }

    function test_tonesAndSizes() {
        compare(Logic.toneToken("error"), "error");
        compare(Logic.toneToken("toString"), "text");
        compare(Logic.pixelSize("normal", 10), 14);
        compare(Logic.pixelSize("bad", 10), 14);
        verify(Logic.pixelSize("sm", 14) < Logic.pixelSize("lg", 14));
    }
}
