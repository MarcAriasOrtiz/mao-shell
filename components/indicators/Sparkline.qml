import QtQuick
import QtQuick.Shapes
import qs.services.theme

// A small history graph (P5-024): `values` (percents, oldest first) as a
// line over a faint fill, scaled from 0 to `ceiling` across the height
// (higher values are cut at the top); the newest
// value at the right edge, `length` samples across the width. Redrawn only
// when the values change.
Item {
    id: root

    property var values: []
    property int length: 60
    property color color: ThemeService.primary
    property bool filled: true
    property real ceiling: 100

    readonly property var points: {
        const list = Array.isArray(root.values) ? root.values : [];
        const step = root.width / Math.max(1, root.length - 1);
        const start = root.width - (list.length - 1) * step;
        const top = root.ceiling > 0 ? root.ceiling : 100;
        return list.map((v, i) => Qt.point(start + i * step, root.height - Math.max(0, Math.min(top, v)) / top * (root.height - 2) - 1));
    }

    implicitWidth: Math.round(120 * ThemeService.uiScale)
    implicitHeight: Math.round(40 * ThemeService.uiScale)

    Shape {
        anchors.fill: parent
        visible: root.points.length > 1
        preferredRendererType: Shape.CurveRenderer

        // The fill under the line.
        ShapePath {
            strokeColor: "transparent"
            fillColor: root.filled ? Qt.alpha(root.color, 0.16) : "transparent"

            // Down to the bottom at both ends, so the area closes under the
            // line.
            PathPolyline {
                path: root.points.length === 0 ? []
                    : [Qt.point(root.points[0].x, root.height)].concat(root.points, [Qt.point(root.points[root.points.length - 1].x, root.height)])
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: 1.5
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap

            PathPolyline {
                path: root.points
            }
        }
    }
}
