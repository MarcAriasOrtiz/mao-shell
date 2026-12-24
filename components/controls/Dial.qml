import QtQuick
import QtQuick.Shapes
import qs.components.motion
import qs.components.text
import qs.services.theme
import "rangeLogic.js" as Logic

// Circular dial. API and keyboard: RangeInput.
//
// The arc and the number show the reported value; while dragging, a dot shows
// the value being asked for. Children are placed in the middle, under the
// number.
RangeInput {
    id: root

    default property alias content: middle.data

    readonly property real thickness: Math.max(8, root.width * 0.08)
    readonly property real arcRadius: (Math.min(root.width, root.height) - root.thickness) / 2 - 2

    implicitWidth: Math.round(140 * ThemeService.uiScale)
    implicitHeight: Math.round(140 * ThemeService.uiScale)

    valueAt: (x, y, previous) => Logic.fromAngle(x - root.width / 2, y - root.height / 2, previous)

    // The arc on screen, animated towards the reported value.
    property real arcValue: root.shownValue

    Behavior on arcValue {
        MoveAnimation { speed: "fast" }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: ThemeService.surfaceHovered
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.arcRadius
                radiusY: root.arcRadius
                startAngle: Logic.DIAL_START
                sweepAngle: Logic.DIAL_SWEEP
            }
        }

        ShapePath {
            strokeColor: root.arcValue > 0.001 ? ThemeService.primary : "transparent"
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.arcRadius
                radiusY: root.arcRadius
                startAngle: Logic.DIAL_START
                sweepAngle: Logic.DIAL_SWEEP * root.arcValue
            }
        }
    }

    Rectangle {
        readonly property real angle: (Logic.DIAL_START + Logic.DIAL_SWEEP * root.target) * Math.PI / 180

        visible: root.dragging
        width: root.thickness + 4
        height: width
        radius: width / 2
        x: root.width / 2 + Math.cos(angle) * root.arcRadius - width / 2
        y: root.height / 2 + Math.sin(angle) * root.arcRadius - height / 2
        color: "transparent"
        border.width: 2
        border.color: ThemeService.text
    }

    Column {
        id: middle

        anchors.centerIn: parent
        spacing: ThemeService.spacingSm

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            size: "lg"
            mono: true
            text: Logic.percent(root.shownValue)
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: root.width / 2
    }
}
