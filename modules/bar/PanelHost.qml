import QtQuick
import qs.services.panels
import qs.services.theme
import "barLogic.js" as Logic

// Shows the open panel (PanelService) of this monitor, drawn inside the bar
// frame as a tab that grows inward from the bar of the widget that owns it
// (COMPONENT_SPECS.md §7.1, §7.2, §7.4). The frame draws its background, so
// the panel joins the bar seamlessly; this item positions the panel, animates
// it (`durationNormal`, instant with reduced motion) and hosts its content.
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
    // The last host shown, kept while the panel animates closed.
    property var shownHost: null

    readonly property string edge: root.shownHost?.edge ?? "top"
    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property real fullWidth: content.implicitWidth + 2 * ThemeService.spacingLg
    readonly property real fullHeight: content.implicitHeight + 2 * ThemeService.spacingLg
    readonly property real radius: Math.min(ThemeService.radiusLg, (root.vertical ? root.width : root.height) / 2)

    property real openness: root.host !== null ? 1 : 0

    Behavior on openness {
        NumberAnimation {
            duration: ThemeService.durationNormal
            easing.type: ThemeService.easing
        }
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

    visible: root.openness > 0
    clip: true
    width: root.vertical ? root.fullWidth * root.openness : root.fullWidth
    height: root.vertical ? root.fullHeight : root.fullHeight * root.openness
    x: {
        if (root.edge === "left")
            return root.frame.leftShown;
        if (root.edge === "right")
            return root.frame.width - root.frame.rightShown - root.width;
        return Logic.place(root.center.x, root.fullWidth, root.inner.x + ThemeService.radiusLg, root.inner.x + root.inner.width - ThemeService.radiusLg);
    }
    y: {
        if (root.edge === "top")
            return root.frame.topShown;
        if (root.edge === "bottom")
            return root.frame.height - root.frame.bottomShown - root.height;
        return Logic.place(root.center.y, root.fullHeight, root.inner.y + ThemeService.radiusLg, root.inner.y + root.inner.height - ThemeService.radiusLg);
    }

    onHostChanged: {
        if (root.host !== null)
            root.shownHost = root.host;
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
        sourceComponent: root.shownHost?.panelComponent ?? null
        focus: true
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
