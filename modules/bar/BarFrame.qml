import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import qs.services.theme
import "barLogic.js" as Logic

// The four perimeter bars of one monitor, drawn as one continuous frame with
// rounded inner corners.
//
// A full-screen layer surface that reserves no space (BarExclusion does). Its
// input region is the frame only, so clicks in the desktop area inside the
// frame, including the rounded corners, reach the windows below. The frame
// uses the `surface` colour with `surfaceOpacity`; blur comes from the
// compositor's layer rule for the "mao-shell-frame" namespace.
//
// Each bar has a visibility mode (BarEdgeState): the frame follows the
// thickness each bar currently shows, an inner corner's radius scales with
// the less shown of the two bars meeting there, and the widgets of a bar that is hidden
// or retracted slide out of view.
// Quickshell creates PanelWindow at runtime; the linter wrongly reports it as uncreatable.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    required property var screenScope
    // Enabled widgets per edge, from widgetLogic.normalize.
    property var widgets: ({ top: [], bottom: [], left: [], right: [] })
    // Validated visibility mode per edge.
    property var modes: ({ top: "always", bottom: "always", left: "always", right: "always" })

    readonly property int innerRadius: ThemeService.radiusLg

    // Thickness shown by each bar right now.
    readonly property real topShown: topState.shown
    readonly property real bottomShown: bottomState.shown
    readonly property real leftShown: leftState.shown
    readonly property real rightShown: rightState.shown

    // The desktop area inside the frame, in window coordinates.
    readonly property rect inner: Qt.rect(root.leftShown, root.topShown,
        Math.max(0, root.width - root.leftShown - root.rightShown),
        Math.max(0, root.height - root.topShown - root.bottomShown))

    readonly property real topLeftRadius: Logic.cornerRadius(root.topShown, ThemeService.barThicknessTop, root.leftShown, ThemeService.barThickness, root.innerRadius)
    readonly property real topRightRadius: Logic.cornerRadius(root.topShown, ThemeService.barThicknessTop, root.rightShown, ThemeService.barThickness, root.innerRadius)
    readonly property real bottomLeftRadius: Logic.cornerRadius(root.bottomShown, ThemeService.barThickness, root.leftShown, ThemeService.barThickness, root.innerRadius)
    readonly property real bottomRightRadius: Logic.cornerRadius(root.bottomShown, ThemeService.barThickness, root.rightShown, ThemeService.barThickness, root.innerRadius)

    // Bar areas, where widgets are placed.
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
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            bottomRightRadius: root.bottomRightRadius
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
                topLeftRadius: root.topLeftRadius
                topRightRadius: root.topRightRadius
                bottomLeftRadius: root.bottomLeftRadius
                bottomRightRadius: root.bottomRightRadius
            }
        }
    }

    // Widgets keep the bar's full size and slide with the shown thickness;
    // the window edge clips them. A hidden bar's widgets are not shown.
    BarEdge {
        id: topEdge

        edge: "top"
        screenScope: root.screenScope
        widgets: root.widgets.top
        visible: root.modes.top !== "hidden"
        x: 0
        y: root.topShown - ThemeService.barThicknessTop
        width: root.width
        height: ThemeService.barThicknessTop
    }

    BarEdge {
        id: bottomEdge

        edge: "bottom"
        screenScope: root.screenScope
        widgets: root.widgets.bottom
        visible: root.modes.bottom !== "hidden"
        x: 0
        y: root.height - root.bottomShown
        width: root.width
        height: ThemeService.barThickness
    }

    BarEdge {
        id: leftEdge

        edge: "left"
        screenScope: root.screenScope
        widgets: root.widgets.left
        visible: root.modes.left !== "hidden"
        x: root.leftShown - ThemeService.barThickness
        y: root.topShown
        width: ThemeService.barThickness
        height: root.inner.height
    }

    BarEdge {
        id: rightEdge

        edge: "right"
        screenScope: root.screenScope
        widgets: root.widgets.right
        visible: root.modes.right !== "hidden"
        x: root.width - root.rightShown
        y: root.topShown
        width: ThemeService.barThickness
        height: root.inner.height
    }

    // Visibility state per bar; each one covers the strip its bar shows, so
    // hovering the indicator line of an auto-hide bar reveals it.
    BarEdgeState {
        id: topState

        mode: root.modes.top
        full: ThemeService.barThicknessTop
        x: 0
        y: 0
        width: root.width
        height: topState.shown
    }

    BarEdgeState {
        id: bottomState

        mode: root.modes.bottom
        full: ThemeService.barThickness
        x: 0
        y: root.height - bottomState.shown
        width: root.width
        height: bottomState.shown
    }

    BarEdgeState {
        id: leftState

        mode: root.modes.left
        full: ThemeService.barThickness
        x: 0
        y: root.topShown
        width: leftState.shown
        height: root.inner.height
    }

    BarEdgeState {
        id: rightState

        mode: root.modes.right
        full: ThemeService.barThickness
        x: root.width - rightState.shown
        y: root.topShown
        width: rightState.shown
        height: root.inner.height
    }
}
