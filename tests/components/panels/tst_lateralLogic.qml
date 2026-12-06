import QtQuick
import QtTest
import "../../../components/panels/lateralLogic.js" as Logic

TestCase {
    name: "LateralLogic"

    function area(width, height) {
        return { x: 50, y: 50, width: width, height: height };
    }

    function test_sizeIgnoresSubpanels() {
        const none = Logic.layout(area(1820, 900), 12, 0);
        compare(none.main, { x: 1150, y: 180, width: 720, height: 640 });
        compare(Logic.layout(area(1820, 900), 12, 2).main, none.main);
    }

    function test_subpanelsSideBySide() {
        const l = Logic.layout(area(1820, 900), 12, 2);
        compare(l.subpanels.map(s => s.x), [726, 302]);
    }

    function test_overlapWhenNarrow() {
        const one = Logic.layout(area(1180, 600), 12, 2);
        compare(one.subpanels[0].x, one.subpanels[1].x);
        verify(one.subpanels[0].x >= 50);
        const tiny = Logic.layout(area(600, 400), 12, 1);
        compare(tiny.main.width, 600);
        compare(tiny.subpanels[0].x, tiny.main.x);
        compare(Logic.layout(area(-10, -10), 12, 1).main.width, 0);
    }
}
