pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.motion
import qs.services.theme
import "../../core/widgetRegistry.js" as Widgets

// The area of one bar, with three sections laid out along the bar: start
// (left or top), center and end (right or bottom). Horizontal on the top and
// bottom bars, vertical on the left and right bars. Each section shows its
// widgets in order, each one in its own WidgetHost.
Item {
    id: root

    // "top", "bottom", "left" or "right".
    required property string edge
    required property var screenScope
    // Enabled widgets of this bar, from widgetRegistry.normalize.
    property var widgets: []

    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    // Where the pointer is while it is over the bar, in the parent's (the
    // frame's) coordinates (hover bulge, P5-002). A HoverHandler does not take
    // events from the widgets.
    readonly property bool pointerOver: pointer.hovered
    readonly property point pointerAt: Qt.point(root.x + pointer.point.position.x, root.y + pointer.point.position.y)

    HoverHandler {
        id: pointer
    }

    // Bar lens (P5-002): set by the frame from its swelling. While it reaches
    // this bar, the bar is drawn through assets/shaders/barlens.frag, which
    // lifts and slightly magnifies every icon and character near `lensAlong`
    // (px along the bar) by up to `lensLift` px and `lensZoom`, scaled by
    // `lensWeight` (0 to 1).
    property real lensAlong: 0
    property real lensWeight: 0
    property real lensHalf: 0
    property real lensLift: 0
    property real lensZoom: 0

    layer.enabled: root.lensWeight > 0.001
    layer.smooth: true
    layer.effect: ShaderEffect {
        readonly property real along: root.lensAlong
        readonly property real halfWidth: root.lensHalf
        readonly property real lift: root.lensLift * Math.min(1.2, root.lensWeight)
        readonly property real zoom: root.lensZoom * Math.min(1.2, root.lensWeight)
        readonly property real vertical: root.vertical ? 1 : 0
        readonly property real inward: root.edge === "top" || root.edge === "left" ? 1 : -1
        readonly property size size: Qt.size(root.width, root.height)

        fragmentShader: `file://${Quickshell.shellPath("assets/shaders/barlens.frag.qsb")}`
    }
    readonly property alias startSection: start
    readonly property alias centerSection: center
    readonly property alias endSection: end

    // The WidgetHost found by this panel name (a widget's id, or the module
    // panel it opens: WidgetHost.panelName), or null.
    function findHost(id: string): var {
        for (const section of [start, center, end]) {
            for (const child of section.children) {
                if (child instanceof WidgetHost && child.panelName === id)
                    return child;
            }
        }
        return null;
    }

    readonly property var sectionItems: ({ start: start, center: center, end: end })

    // The shown WidgetHost under a point of this item, or null (edit mode).
    function hostAt(x: real, y: real): var {
        for (const section of [start, center, end]) {
            for (const child of section.children) {
                if (!(child instanceof WidgetHost) || !child.visible)
                    continue;
                const p = child.mapFromItem(root, x, y);
                if (p.x >= 0 && p.y >= 0 && p.x < child.width && p.y < child.height)
                    return child;
            }
        }
        return null;
    }

    // A section's shown widgets along the bar, in this item's coordinates:
    // [{ id, start, size }], without `skip` (editLogic.dropPoint).
    function sectionHosts(name: string, skip: string): var {
        const section = root.sectionItems[name];
        const out = [];
        for (const child of section?.children ?? []) {
            if (!(child instanceof WidgetHost) || child.widget.id === skip)
                continue;
            const p = child.mapToItem(root, 0, 0);
            out.push({ id: child.widget.id, start: root.vertical ? p.y : p.x, size: child.visible ? root.lengthOf(child) : 0 });
        }
        return out;
    }

    // Where an empty section's drop marker goes, along the bar.
    function sectionAnchor(name: string): real {
        return name === "start" ? ThemeService.spacingMd : name === "end" ? root.length - ThemeService.spacingMd : root.length / 2;
    }

    // A section's widget list as a string, so a configuration change that does
    // not touch this section does not rebuild (and reload) its widgets.
    function sectionKey(section: string): string {
        return JSON.stringify(Widgets.sectionWidgets(root.widgets, section));
    }

    readonly property real length: root.vertical ? root.height : root.width

    function lengthOf(item: Item): real {
        return root.vertical ? item.height : item.width;
    }

    // Length a widget may use: its section's room minus the other visible
    // widgets and the spacing between them. Only widgets that declare `room`
    // use it (WidgetHost); one such widget per section avoids a binding loop.
    function roomFor(section: Section, host: Item): real {
        let others = 0;
        for (const child of section.children) {
            if (child !== host && child instanceof WidgetHost && child.visible)
                others += root.lengthOf(child) + section.spacing;
        }
        return Math.max(0, section.room - others);
    }

    component Section: Grid {
        id: section

        required property string name
        readonly property string key: root.sectionKey(section.name)
        // Free length for this section: the center section may use what the
        // longer of start and end leaves on both sides; start and end share
        // what the center leaves.
        readonly property real room: section.name === "center"
            ? root.length - 2 * (Math.max(root.lengthOf(start), root.lengthOf(end)) + ThemeService.spacingMd + ThemeService.spacingLg)
            : (root.length - root.lengthOf(center)) / 2 - ThemeService.spacingMd - ThemeService.spacingLg

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacing
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        // The others make room smoothly when a widget appears, goes or changes
        // size (P5-003); not while the bar is hidden. Widgets grow in on
        // their own (WidgetHost): an interrupted positioner "add" transition
        // can leave an item half faded.
        move: Transition {
            enabled: root.visible && ThemeService.moving

            MoveAnimation {
                properties: "x,y"
            }
        }

        Repeater {
            model: JSON.parse(section.key)

            delegate: WidgetHost {
                id: host

                required property var modelData

                widget: modelData
                room: root.roomFor(section, host)
                edge: root.edge
                vertical: root.vertical
                screenScope: root.screenScope
            }
        }
    }

    Section {
        id: start

        name: "start"
        anchors {
            left: root.vertical ? undefined : parent.left
            leftMargin: ThemeService.spacingMd
            top: root.vertical ? parent.top : undefined
            topMargin: ThemeService.spacingMd
            verticalCenter: root.vertical ? undefined : parent.verticalCenter
            horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        }
    }

    Section {
        id: center

        name: "center"
        anchors.centerIn: parent
    }

    Section {
        id: end

        name: "end"
        anchors {
            right: root.vertical ? undefined : parent.right
            rightMargin: ThemeService.spacingMd
            bottom: root.vertical ? parent.bottom : undefined
            bottomMargin: ThemeService.spacingMd
            verticalCenter: root.vertical ? undefined : parent.verticalCenter
            horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        }
    }
}
