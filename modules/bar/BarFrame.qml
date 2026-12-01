import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import qs.services.theme

// The four perimeter bars of one monitor, drawn as one continuous frame with
// rounded inner corners.
//
// A full-screen layer surface that reserves no space (BarExclusion does). Its
// input region is the frame only, so clicks in the desktop area inside the
// frame, including the rounded corners, reach the windows below. The frame
// uses the `surface` colour with `surfaceOpacity`; blur comes from the
// compositor's layer rule for the "mao-shell-frame" namespace.
// Quickshell creates PanelWindow at runtime; the linter wrongly reports it as uncreatable.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    required property var screenScope
    // Enabled widgets per edge, from widgetLogic.normalize.
    property var widgets: ({ top: [], bottom: [], left: [], right: [] })

    readonly property int topThickness: ThemeService.barThicknessTop
    readonly property int sideThickness: ThemeService.barThickness
    readonly property int bottomThickness: ThemeService.barThickness
    readonly property int innerRadius: ThemeService.radiusLg

    // The desktop area inside the frame, in window coordinates.
    readonly property rect inner: Qt.rect(root.sideThickness, root.topThickness,
        Math.max(0, root.width - 2 * root.sideThickness),
        Math.max(0, root.height - root.topThickness - root.bottomThickness))

    // Bar areas, where widgets are placed (P2-004).
    readonly property alias topEdge: topEdge
    readonly property alias bottomEdge: bottomEdge
    readonly property alias leftEdge: leftEdge
    readonly property alias rightEdge: rightEdge

    screen: root.screenScope.screen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    mask: Region {
        width: root.width
        height: root.height

        Region {
            intersection: Intersection.Subtract
            x: root.inner.x
            y: root.inner.y
            width: root.inner.width
            height: root.inner.height
            radius: root.innerRadius
        }
    }

    WlrLayershell.namespace: "mao-shell-frame"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, ThemeService.surfaceOpacity)
            strokeColor: "transparent"
            strokeWidth: 0
            fillRule: ShapePath.OddEvenFill

            PathRectangle {
                width: root.width
                height: root.height
            }

            PathRectangle {
                x: root.inner.x
                y: root.inner.y
                width: root.inner.width
                height: root.inner.height
                radius: root.innerRadius
            }
        }
    }

    BarEdge {
        id: topEdge

        edge: "top"
        screenScope: root.screenScope
        widgets: root.widgets.top
        x: 0
        y: 0
        width: root.width
        height: root.topThickness
    }

    BarEdge {
        id: bottomEdge

        edge: "bottom"
        screenScope: root.screenScope
        widgets: root.widgets.bottom
        x: 0
        y: root.height - root.bottomThickness
        width: root.width
        height: root.bottomThickness
    }

    BarEdge {
        id: leftEdge

        edge: "left"
        screenScope: root.screenScope
        widgets: root.widgets.left
        x: 0
        y: root.topThickness
        width: root.sideThickness
        height: root.inner.height
    }

    BarEdge {
        id: rightEdge

        edge: "right"
        screenScope: root.screenScope
        widgets: root.widgets.right
        x: root.width - root.sideThickness
        y: root.topThickness
        width: root.sideThickness
        height: root.inner.height
    }
}
