import QtQuick
import QtQuick.Shapes
import qs.components.motion
import qs.services.theme

// A circular gauge (P5-024): `value` from 0 to 1 as an arc that starts at
// the top and goes clockwise, over a faint full circle; in the warning colour
// from `highAt`. Children are placed in the middle. The arc moves to new
// values with the theme's motion (none with animations off).
Item {
    id: root

    property real value: 0
    property real highAt: 0.9
    property color color: ThemeService.primary
    property string label: ""
    default property alias content: middle.data

    readonly property real level: Number.isFinite(root.value) ? Math.max(0, Math.min(1, root.value)) : 0
    readonly property real thickness: Math.max(3, Math.min(root.width, root.height) * 0.09)
    readonly property real radius: (Math.min(root.width, root.height) - root.thickness) / 2

    // The arc on screen.
    property real shown: root.level

    Behavior on shown {
        MoveAnimation { speed: "fast" }
    }

    implicitWidth: Math.round(64 * ThemeService.uiScale)
    implicitHeight: Math.round(64 * ThemeService.uiScale)

    Accessible.role: Accessible.ProgressBar
    Accessible.name: root.label
    Accessible.ignored: root.label === ""

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: ThemeService.surfaceHovered
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.radius
                radiusY: root.radius
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.level >= root.highAt ? ThemeService.warning : root.color
            strokeWidth: root.shown > 0 ? root.thickness : 0
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.radius
                radiusY: root.radius
                startAngle: -90
                sweepAngle: 360 * root.shown
            }
        }
    }

    Item {
        id: middle

        anchors.centerIn: parent
        width: childrenRect.width
        height: childrenRect.height
    }
}
