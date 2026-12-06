import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import qs.services.config
import qs.components.motion
import qs.services.layout
import qs.services.panels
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
//
// The open panel of this monitor (PanelHost) is drawn as part of the same
// shape and input region. While a pinned panel is open the frame takes
// keyboard focus and a Hyprland focus grab, so Escape or a click outside
// closes it.
//
// Hover bulge (P5-002, setting `bars.hover`): the inner edge of the bar under
// the pointer swells softly toward the desktop where the pointer is, as part of
// the frame's own shape, and settles back when it leaves. The input region
// does not change, so the swelling never takes clicks from the windows below.
//
// Desktop Edit Mode (EditModeService, P4-020): every bar is shown at full
// size (also hidden and auto-hide ones; what they reserve does not change),
// the frame takes all input of its monitor for the edit layer, the desktop
// area is dimmed, and the monitor where edit mode started shows the edit
// panel and takes the keyboard.
// Quickshell creates PanelWindow at runtime; the linter wrongly reports it as uncreatable.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    required property var screenScope
    // Enabled widgets per edge, from widgetRegistry.normalize.
    property var widgets: ({ top: [], bottom: [], left: [], right: [] })
    // Validated visibility mode per edge.
    property var modes: ({ top: "always", bottom: "always", left: "always", right: "always" })

    readonly property int innerRadius: ThemeService.radiusLg
    readonly property bool editing: EditModeService.active
    readonly property bool editScreen: root.editing && EditModeService.screen === (root.screenScope?.name ?? "")
    // The modes the bars show: all "always" while editing.
    readonly property var shownModes: root.editing ? ({ top: "always", bottom: "always", left: "always", right: "always" }) : root.modes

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

    // Hover bulge: its size for the setting and motion level, and one swelling
    // per edge (frame coordinates along that edge).
    readonly property var bulgeSize: Logic.bulge(ConfigService.values.bars?.hover, ThemeService.motion)

    component Swell: Item {
        id: swell

        required property var bar
        // { amplitude, half } from barLogic.bulge, and whether edit mode is on.
        property var size: ({ amplitude: 0, half: 0 })
        property bool editing: false
        // The straight part of the hole's edge, and where the bar starts, along it.
        required property real from
        required property real to
        property real offset: 0

        readonly property real half: swell.size.half
        readonly property bool fits: swell.to - swell.from >= 2 * swell.half && swell.half > 0
        readonly property real target: swell.bar.visible && !swell.editing && swell.fits
            ? Logic.bulgeCenter(swell.offset + swell.bar.pointerAlong, swell.from, swell.to, swell.half) : NaN
        property real center: (swell.from + swell.to) / 2
        property real amplitude: isNaN(swell.target) ? 0 : swell.size.amplitude
        // What the path draws: always a valid centre inside the straight part.
        readonly property real c: swell.fits ? Math.min(Math.max(swell.center, swell.from + swell.half), swell.to - swell.half) : (swell.from + swell.to) / 2
        readonly property real a: swell.fits ? swell.amplitude : 0
        property bool snap: true

        visible: false

        // A new swelling starts at the pointer; a running one follows it.
        onTargetChanged: {
            if (isNaN(swell.target))
                return;
            swell.snap = swell.amplitude < 0.5;
            swell.center = swell.target;
            swell.snap = false;
        }

        Behavior on amplitude {
            enabled: ThemeService.moving

            SpringFollow {}
        }

        Behavior on center {
            enabled: ThemeService.moving && !swell.snap

            SpringFollow {}
        }
    }

    Swell {
        id: topSwell

        size: root.bulgeSize
        editing: root.editing

        bar: topEdge
        from: root.inner.x + root.topLeftRadius
        to: root.inner.x + root.inner.width - root.topRightRadius
    }

    Swell {
        id: bottomSwell

        size: root.bulgeSize
        editing: root.editing

        bar: bottomEdge
        from: root.inner.x + root.bottomLeftRadius
        to: root.inner.x + root.inner.width - root.bottomRightRadius
    }

    Swell {
        id: leftSwell

        size: root.bulgeSize
        editing: root.editing

        bar: leftEdge
        offset: leftEdge.y
        from: root.inner.y + root.topLeftRadius
        to: root.inner.y + root.inner.height - root.bottomLeftRadius
    }

    Swell {
        id: rightSwell

        size: root.bulgeSize
        editing: root.editing

        bar: rightEdge
        offset: rightEdge.y
        from: root.inner.y + root.topRightRadius
        to: root.inner.y + root.inner.height - root.bottomRightRadius
    }

    // The open panel's rectangle (empty when closed) and its corner radii,
    // rounded on the side away from its bar.
    readonly property rect panelRect: panel.visible ? Qt.rect(panel.x, panel.y, panel.width, panel.height) : Qt.rect(0, 0, 0, 0)
    readonly property real panelFarRadius: panel.radius
    readonly property bool panelPinned: panel.pinned

    // The WidgetHost of the widget with this id on any bar, or null.
    function findHost(id: string): var {
        for (const edge of [topEdge, bottomEdge, leftEdge, rightEdge]) {
            const host = edge.findHost(id);
            if (host !== null)
                return host;
        }
        return null;
    }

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

        Region {
            intersection: Intersection.Combine
            // Everything while a drag that started in the panel goes on: the
            // compositor ends it when the pointer leaves the input region.
            x: panel.held ? 0 : root.panelRect.x
            y: panel.held ? 0 : root.panelRect.y
            width: panel.held ? root.width : root.panelRect.width
            height: panel.held ? root.height : root.panelRect.height
        }

        // Everything while editing.
        Region {
            intersection: Intersection.Combine
            width: root.editing ? root.width : 0
            height: root.editing ? root.height : 0
        }

        Region {
            intersection: Intersection.Combine
            x: cards.x
            y: cards.y
            width: cards.visible ? cards.width : 0
            height: cards.visible ? cards.height : 0
        }
    }

    WlrLayershell.namespace: "mao-shell-frame"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: root.panelPinned || root.editScreen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // The grab starts a moment after the pinned panel opens: the frame must
    // already accept keyboard focus (Exclusive) when Hyprland applies the
    // grab, otherwise the grab is cleared at once and the panel closes.
    HyprlandFocusGrab {
        id: grab

        active: root.panelPinned && grabDelay.ready
        windows: [root]
        onCleared: {
            if (root.panelPinned)
                PanelService.close(panel.host?.widget?.id ?? "");
        }
    }

    Timer {
        id: grabDelay

        property bool ready: false

        interval: 50
        onTriggered: grabDelay.ready = true
    }

    onPanelPinnedChanged: {
        grabDelay.ready = false;
        if (root.panelPinned)
            grabDelay.restart();
        else
            grabDelay.stop();
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, ThemeService.surfaceOpacity)
            strokeColor: "transparent"
            strokeWidth: 0
            fillRule: ShapePath.OddEvenFill

            // One pixel past the window on every side: a hole edge that
            // coincides with the outer one (a hidden bar) is filled wrongly by
            // the curve renderer.
            PathRectangle {
                x: -1
                y: -1
                width: root.width + 2
                height: root.height + 2
            }

            // The desktop area, clockwise from the top-left corner, with a
            // swelling on each edge (flat while its amplitude is 0).
            PathMove {
                x: root.inner.x + root.topLeftRadius
                y: root.inner.y
            }

            PathLine {
                x: topSwell.c - topSwell.half
                y: root.inner.y
            }

            PathCubic {
                x: topSwell.c
                y: root.inner.y + topSwell.a
                control1X: topSwell.c - topSwell.half / 2
                control1Y: root.inner.y
                control2X: topSwell.c - topSwell.half / 2
                control2Y: root.inner.y + topSwell.a
            }

            PathCubic {
                x: topSwell.c + topSwell.half
                y: root.inner.y
                control1X: topSwell.c + topSwell.half / 2
                control1Y: root.inner.y + topSwell.a
                control2X: topSwell.c + topSwell.half / 2
                control2Y: root.inner.y
            }

            PathLine {
                x: root.inner.x + root.inner.width - root.topRightRadius
                y: root.inner.y
            }

            PathArc {
                x: root.inner.x + root.inner.width
                y: root.inner.y + root.topRightRadius
                radiusX: root.topRightRadius
                radiusY: root.topRightRadius
            }

            PathLine {
                x: root.inner.x + root.inner.width
                y: rightSwell.c - rightSwell.half
            }

            PathCubic {
                x: root.inner.x + root.inner.width - rightSwell.a
                y: rightSwell.c
                control1X: root.inner.x + root.inner.width
                control1Y: rightSwell.c - rightSwell.half / 2
                control2X: root.inner.x + root.inner.width - rightSwell.a
                control2Y: rightSwell.c - rightSwell.half / 2
            }

            PathCubic {
                x: root.inner.x + root.inner.width
                y: rightSwell.c + rightSwell.half
                control1X: root.inner.x + root.inner.width - rightSwell.a
                control1Y: rightSwell.c + rightSwell.half / 2
                control2X: root.inner.x + root.inner.width
                control2Y: rightSwell.c + rightSwell.half / 2
            }

            PathLine {
                x: root.inner.x + root.inner.width
                y: root.inner.y + root.inner.height - root.bottomRightRadius
            }

            PathArc {
                x: root.inner.x + root.inner.width - root.bottomRightRadius
                y: root.inner.y + root.inner.height
                radiusX: root.bottomRightRadius
                radiusY: root.bottomRightRadius
            }

            PathLine {
                x: bottomSwell.c + bottomSwell.half
                y: root.inner.y + root.inner.height
            }

            PathCubic {
                x: bottomSwell.c
                y: root.inner.y + root.inner.height - bottomSwell.a
                control1X: bottomSwell.c + bottomSwell.half / 2
                control1Y: root.inner.y + root.inner.height
                control2X: bottomSwell.c + bottomSwell.half / 2
                control2Y: root.inner.y + root.inner.height - bottomSwell.a
            }

            PathCubic {
                x: bottomSwell.c - bottomSwell.half
                y: root.inner.y + root.inner.height
                control1X: bottomSwell.c - bottomSwell.half / 2
                control1Y: root.inner.y + root.inner.height - bottomSwell.a
                control2X: bottomSwell.c - bottomSwell.half / 2
                control2Y: root.inner.y + root.inner.height
            }

            PathLine {
                x: root.inner.x + root.bottomLeftRadius
                y: root.inner.y + root.inner.height
            }

            PathArc {
                x: root.inner.x
                y: root.inner.y + root.inner.height - root.bottomLeftRadius
                radiusX: root.bottomLeftRadius
                radiusY: root.bottomLeftRadius
            }

            PathLine {
                x: root.inner.x
                y: leftSwell.c + leftSwell.half
            }

            PathCubic {
                x: root.inner.x + leftSwell.a
                y: leftSwell.c
                control1X: root.inner.x
                control1Y: leftSwell.c + leftSwell.half / 2
                control2X: root.inner.x + leftSwell.a
                control2Y: leftSwell.c + leftSwell.half / 2
            }

            PathCubic {
                x: root.inner.x
                y: leftSwell.c - leftSwell.half
                control1X: root.inner.x + leftSwell.a
                control1Y: leftSwell.c - leftSwell.half / 2
                control2X: root.inner.x
                control2Y: leftSwell.c - leftSwell.half / 2
            }

            PathLine {
                x: root.inner.x
                y: root.inner.y + root.topLeftRadius
            }

            PathArc {
                x: root.inner.x + root.topLeftRadius
                y: root.inner.y
                radiusX: root.topLeftRadius
                radiusY: root.topLeftRadius
            }
        }

        // The open panel, drawn as its own path inside the frame's hole (one
        // odd-even path with an extra rectangle mis-triangulates).
        ShapePath {
            fillColor: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, ThemeService.surfaceOpacity)
            strokeColor: "transparent"
            strokeWidth: 0

            PathRectangle {
                x: root.panelRect.x
                y: root.panelRect.y
                width: root.panelRect.width
                height: root.panelRect.height
                topLeftRadius: panel.edge === "bottom" || panel.edge === "right" ? root.panelFarRadius : 0
                topRightRadius: panel.edge === "bottom" || panel.edge === "left" ? root.panelFarRadius : 0
                bottomLeftRadius: panel.edge === "top" || panel.edge === "right" ? root.panelFarRadius : 0
                bottomRightRadius: panel.edge === "top" || panel.edge === "left" ? root.panelFarRadius : 0
            }
        }
    }

    // The desktop area, dimmed while editing.
    Rectangle {
        visible: root.editing
        x: root.inner.x
        y: root.inner.y
        width: root.inner.width
        height: root.inner.height
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: ThemeService.scrim
        opacity: 0.35
    }

    // Widgets keep the bar's full size and slide with the shown thickness;
    // the window edge clips them. Widgets of a hidden or retracted bar are not
    // visible, so they stop what they only do while shown (polling).
    BarEdge {
        id: topEdge

        edge: "top"
        screenScope: root.screenScope
        widgets: root.widgets.top
        visible: root.shownModes.top !== "hidden" && root.topShown > ThemeService.barIndicatorThickness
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
        visible: root.shownModes.bottom !== "hidden" && root.bottomShown > ThemeService.barIndicatorThickness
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
        visible: root.shownModes.left !== "hidden" && root.leftShown > ThemeService.barIndicatorThickness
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
        visible: root.shownModes.right !== "hidden" && root.rightShown > ThemeService.barIndicatorThickness
        x: root.width - root.rightShown
        y: root.topShown
        width: ThemeService.barThickness
        height: root.inner.height
    }

    // Visibility state per bar; each one covers the strip its bar shows, so
    // hovering the indicator line of an auto-hide bar reveals it.
    BarEdgeState {
        id: topState

        mode: root.shownModes.top
        held: panel.visible && panel.edge === "top"
        full: ThemeService.barThicknessTop
        x: 0
        y: 0
        width: root.width
        height: topState.shown
    }

    BarEdgeState {
        id: bottomState

        mode: root.shownModes.bottom
        held: panel.visible && panel.edge === "bottom"
        full: ThemeService.barThickness
        x: 0
        y: root.height - bottomState.shown
        width: root.width
        height: bottomState.shown
    }

    BarEdgeState {
        id: leftState

        mode: root.shownModes.left
        held: panel.visible && panel.edge === "left"
        full: ThemeService.barThickness
        x: 0
        y: root.topShown
        width: leftState.shown
        height: root.inner.height
    }

    BarEdgeState {
        id: rightState

        mode: root.shownModes.right
        held: panel.visible && panel.edge === "right"
        full: ThemeService.barThickness
        x: root.width - rightState.shown
        y: root.topShown
        width: rightState.shown
        height: root.inner.height
    }

    // Hidden while a panel is open on this monitor: it could cover them.
    NotificationCards {
        id: cards

        visible: cards.count > 0 && !panel.visible && !root.editing && PanelService.resolveScreen("") === (root.screenScope?.name ?? "")
        x: root.width - root.rightShown - cards.width
        y: root.height - root.bottomShown - root.innerRadius - cards.height
        maxHeight: root.inner.height - 2 * root.innerRadius
    }

    EditLayer {
        anchors.fill: parent
        edges: [topEdge, bottomEdge, leftEdge, rightEdge]
    }

    Loader {
        id: editPanel

        active: root.editScreen
        x: root.inner.x + (root.inner.width - editPanel.width) / 2
        y: root.inner.y + (root.inner.height - editPanel.height) / 2

        sourceComponent: EditPanel {
            focus: true
            Component.onCompleted: forceActiveFocus()
        }
    }

    PanelHost {
        id: panel

        frame: root
        screenScope: root.screenScope
    }
}
