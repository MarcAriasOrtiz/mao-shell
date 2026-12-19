pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.services.theme

// A ring split in parts (P5-020, the wellbeing chart): `segments` as
// [{ share, color }] (shares from 0 to 1, adding up to at most 1), drawn
// clockwise from the top with a small gap of the surface between parts.
// Children are placed in the middle. Colour never carries identity alone:
// the owner shows a legend with names and percentages.
//
// Properties: segments, label (accessible name of the chart), thickness.
Item {
    id: root

    property var segments: []
    property string label: ""
    property real thickness: Math.max(6, Math.min(root.width, root.height) * 0.14)
    default property alias content: middle.data

    readonly property real radius: (Math.min(root.width, root.height) - root.thickness) / 2
    // 2 px of surface between parts, as an angle on the ring.
    readonly property real gapDegrees: root.radius > 0 && root.segments.length > 1 ? 2 / root.radius * 180 / Math.PI : 0
    // Where each part starts, in degrees from the top.
    readonly property var starts: {
        const out = [];
        let at = 0;
        for (const s of root.segments) {
            out.push(at);
            at += 360 * Math.max(0, Number(s?.share) || 0);
        }
        return out;
    }

    implicitWidth: Math.round(160 * ThemeService.uiScale)
    implicitHeight: implicitWidth

    Accessible.role: Accessible.Chart
    Accessible.name: root.label

    // The empty ring, under the parts.
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: ThemeService.surfaceHovered
            strokeWidth: root.thickness

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.radius
                radiusY: root.radius
                startAngle: 0
                sweepAngle: 360
            }
        }
    }

    Repeater {
        model: root.segments

        Shape {
            id: part

            required property var modelData
            required property int index
            readonly property real sweep: Math.max(0, 360 * (Number(part.modelData?.share) || 0) - root.gapDegrees)

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            visible: part.sweep > 0

            ShapePath {
                fillColor: "transparent"
                strokeColor: part.modelData?.color ?? ThemeService.primary
                strokeWidth: root.thickness
                capStyle: ShapePath.FlatCap

                PathAngleArc {
                    centerX: root.width / 2
                    centerY: root.height / 2
                    radiusX: root.radius
                    radiusY: root.radius
                    startAngle: -90 + root.starts[part.index] + root.gapDegrees / 2
                    sweepAngle: part.sweep
                }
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
