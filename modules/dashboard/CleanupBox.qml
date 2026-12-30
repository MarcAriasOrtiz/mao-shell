import QtQuick
import qs.services.theme

// The box of a row of the cleanup (P7-001), in the colour of what it stands
// for, with a check mark when chosen. The row takes the clicks and the keys.
Rectangle {
    id: root

    property color swatch: ThemeService.primary
    property bool checked: false

    width: Math.round(ThemeService.textSize * 1.25)
    height: width
    radius: Math.round(width / 4)
    color: root.checked ? root.swatch : "transparent"
    border.width: 2
    border.color: root.swatch

    // The surface on a colour that stands out from it.
    Canvas {
        anchors.fill: parent
        visible: root.checked
        property color ink: ThemeService.surface

        onInkChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.strokeStyle = ink;
            c.lineWidth = width * 0.14;
            c.lineCap = "round";
            c.lineJoin = "round";
            c.moveTo(width * 0.27, height * 0.52);
            c.lineTo(width * 0.44, height * 0.69);
            c.lineTo(width * 0.74, height * 0.34);
            c.stroke();
        }
    }
}
