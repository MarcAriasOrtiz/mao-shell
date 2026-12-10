pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.motion
import qs.services.panels
import qs.services.theme
import "barLogic.js" as Logic

// Shows the open panel (PanelService) of this monitor, drawn inside the bar
// frame as a tab that grows inward from the bar of the widget that owns it
// (COMPONENT_SPECS.md §7.1, §7.2, §7.4). The frame draws its background, so
// the panel joins the bar seamlessly; this item positions the panel, animates
// it and hosts its content.
//
// Motion (P5-004): the tab grows out of the bar's hover swelling at the widget
// (the frame draws it as part of the same border, with soft fillets where it
// meets the bar) with an elastic settle (Openness), and closes quicker; the
// content appears from the bar outward (assets/shaders/reveal.frag). A panel
// that would end close to a neighbouring bar reaches it and fills the corner
// (barLogic.panelGeometry). Moving from one widget's
// panel to another's while open slides and resizes the tab and reveals the new
// content again; moving to a widget on another bar grows the tab out of that
// widget instead (sliding only makes sense along one bar). All of it is
// instant below the full motion level.
//
// Hover panels close `PANEL_CLOSE_DELAY_MS` after the pointer has left both
// the trigger and the panel, and never while a button pressed inside is held (a
// drag may leave the panel). Pinned panels take keyboard focus here; Escape
// closes them (click-outside is handled by the frame's focus grab).
FocusScope {
    id: root

    // The BarFrame: inner area, shown thicknesses and findHost().
    required property var frame
    required property var screenScope

    readonly property bool open: PanelService.activeName !== "" && PanelService.activeScreen === (root.screenScope?.name ?? "")
    readonly property var host: root.open && !PanelService.isSurface(PanelService.activeName) ? root.frame.findHost(PanelService.activeName) : null
    readonly property bool pinned: root.host !== null && PanelService.mode === "pinned"
    // The last host shown, kept while the panel animates closed, and the
    // panel's name then.
    property var shownHost: null
    property string shownName: ""

    readonly property string edge: root.shownHost?.edge ?? "top"
    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property real fullWidth: content.implicitWidth + 2 * ThemeService.spacingLg
    readonly property real fullHeight: content.implicitHeight + 2 * ThemeService.spacingLg
    // The size shown at full openness: it follows a new content's size
    // smoothly while the panel stays open.
    property real shownWidth: root.fullWidth
    property real shownHeight: root.fullHeight
    readonly property bool settled: root.open && !opening.running

    // Content that moves its own size (`readonly property bool animatesSize`)
    // is followed as it is.
    readonly property bool contentAnimates: content.item !== null && "animatesSize" in content.item && content.item.animatesSize === true

    Behavior on shownWidth {
        enabled: root.settled && !root.contentAnimates

        // Moving to another widget's panel: as long as its content's reveal.
        NumberAnimation {
            duration: ThemeService.panelDuration
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on shownHeight {
        enabled: root.settled && !root.contentAnimates

        // Moving to another widget's panel: as long as its content's reveal.
        NumberAnimation {
            duration: ThemeService.panelDuration
            easing.type: Easing.InOutCubic
        }
    }
    readonly property real radius: Math.min(ThemeService.radiusLg, (root.vertical ? root.width : root.height) / 2)

    readonly property real openness: opening.value

    Openness {
        id: opening

        open: root.host !== null
    }

    // Centre of the trigger widget in frame coordinates.
    function hostCenter(): point {
        const h = root.shownHost;
        if (h === null || root.parent === null)
            return Qt.point(0, 0);
        // Reference what moves the trigger so the binding follows it: its own
        // geometry, the monitor size (sections are anchored to the bar ends)
        // and opening, since the last host is kept between openings.
        void (h.x + h.y + h.width + h.height + root.frame.width + root.frame.height + (root.open ? 1 : 0));
        return h.mapToItem(root.parent, h.width / 2, h.height / 2);
    }

    readonly property point center: root.hostCenter()
    readonly property rect inner: root.frame.inner

    readonly property var geometry: Logic.panelGeometry({
        edge: root.edge,
        center: root.vertical ? root.center.y : root.center.x,
        fullAlong: root.vertical ? root.shownHeight : root.shownWidth,
        fullDepth: root.vertical ? root.shownWidth : root.shownHeight,
        inner: root.inner,
        margin: ThemeService.radiusLg,
        snap: Logic.PANEL_SNAP,
        startAlong: root.frame.bulgeSize.half,
        startDepth: Math.max(2, root.frame.bulgeSize.amplitude),
        openness: root.openness
    })
    // Sides that reach the neighbouring bars.
    readonly property bool snapLow: root.geometry.snapLow
    readonly property bool snapHigh: root.geometry.snapHigh

    visible: root.openness > 0
    clip: true
    width: root.geometry.width
    height: root.geometry.height
    x: root.geometry.x
    y: root.geometry.y

    Behavior on x {
        enabled: root.settled && !root.vertical

        // Moving to another widget's panel: as long as its content's reveal.
        NumberAnimation {
            duration: ThemeService.panelDuration
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on y {
        enabled: root.settled && root.vertical

        // Moving to another widget's panel: as long as its content's reveal.
        NumberAnimation {
            duration: ThemeService.panelDuration
            easing.type: Easing.InOutCubic
        }
    }

    onHostChanged: {
        if (root.host !== null) {
            if (root.host !== root.shownHost || !revealing.running && root.openness < 1)
                root.reveal();
            // Another bar: grow again before the geometry changes, so the
            // slide behaviours (enabled only while settled) stay off.
            if (root.shownHost !== null && root.host.edge !== root.shownHost.edge && root.openness > 0)
                opening.regrow();
            root.shownHost = root.host;
            root.shownName = PanelService.activeName;
        }
    }

    // Content reveal, from the bar outward.
    property real revealed: 1

    function reveal() {
        if (!ThemeService.moving)
            return;
        root.revealed = 0;
        revealing.restart();
    }

    NumberAnimation {
        id: revealing

        target: root
        property: "revealed"
        from: 0
        to: 1
        duration: ThemeService.panelDuration + 4 * ThemeService.staggerDelay
        easing.type: Easing.OutQuad
    }
    onPinnedChanged: {
        if (root.pinned)
            root.forceActiveFocus();
    }
    Keys.onEscapePressed: event => {
        if (!event.isAutoRepeat)
            PanelService.back();
    }

    // Content stays at the bar's far side of the panel, so it slides in with
    // the panel instead of being squeezed.
    Loader {
        id: content

        active: root.open || root.openness > 0
        // A widget's panel, or a module's (PanelService.registerPanel).
        sourceComponent: root.shownHost?.panelComponent ?? PanelService.panelComponent(root.shownName)
        focus: true
        layer.enabled: root.revealed < 1
        layer.effect: ShaderEffect {
            readonly property real progress: root.revealed
            readonly property point direction: root.edge === "top" ? Qt.point(0, 1) : root.edge === "bottom" ? Qt.point(0, -1)
                : root.edge === "left" ? Qt.point(1, 0) : Qt.point(-1, 0)
            readonly property real softness: 0.35

            fragmentShader: `file://${Quickshell.shellPath("assets/shaders/reveal.frag.qsb")}`
        }
        x: {
            if (root.edge === "left")
                return root.width - ThemeService.spacingLg - content.width;
            if (root.edge === "right")
                return ThemeService.spacingLg;
            return (root.width - content.width) / 2;
        }
        y: {
            if (root.edge === "top")
                return root.height - ThemeService.spacingLg - content.height;
            if (root.edge === "bottom")
                return ThemeService.spacingLg;
            return (root.height - content.height) / 2;
        }
    }

    // The panel's shape as rectangles in the parent's (frame) coordinates, for
    // a stepped panel; [] for a plain one. Content that declares
    // `readonly property var parts` (rects in its own coordinates) gets each
    // one grown by the padding and kept inside the panel.
    readonly property var parts: {
        const item = content.item;
        const own = item !== null && "parts" in item ? item.parts : [];
        if (!Array.isArray(own) || own.length < 2 || root.parent === null)
            return [];
        // Reference what moves the content, so this follows it.
        void (root.x + root.y + root.width + root.height + content.x + content.y);
        const pad = ThemeService.spacingLg;
        return own.map(r => {
            const p = item.mapToItem(root.parent, r.x - pad, r.y - pad);
            const x0 = Math.max(root.x, p.x), y0 = Math.max(root.y, p.y);
            const x1 = Math.min(root.x + root.width, p.x + r.width + 2 * pad);
            const y1 = Math.min(root.y + root.height, p.y + r.height + 2 * pad);
            return Qt.rect(x0, y0, Math.max(0, x1 - x0), Math.max(0, y1 - y0));
        });
    }

    // Content that declares `property string edge` learns the panel's bar.
    Binding {
        target: content.item
        property: "edge"
        value: root.edge
        when: content.item !== null && "edge" in content.item
    }

    HoverHandler {
        id: hover
    }

    // A button pressed inside the panel is still down.
    readonly property alias held: press.active

    // Above the content, so it sees every press; it never takes one.
    Item {
        anchors.fill: parent
        z: 1

        PointHandler {
            id: press
        }
    }

    readonly property bool pointerInside: hover.hovered || root.held || (root.shownHost?.hovered ?? false)

    function updateCloseDelay() {
        if (root.open && PanelService.mode === "hover" && !root.pointerInside)
            closeDelay.restart();
        else
            closeDelay.stop();
    }

    onPointerInsideChanged: root.updateCloseDelay()
    onOpenChanged: root.updateCloseDelay()

    Connections {
        target: PanelService

        function onModeChanged() {
            root.updateCloseDelay();
        }
    }

    Timer {
        id: closeDelay

        interval: Logic.PANEL_CLOSE_DELAY_MS
        onTriggered: PanelService.closeHover(PanelService.activeName)
    }
}
