pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.layout
import qs.services.theme
import "editLogic.js" as Logic
import "../../services/config/barSettingsLogic.js" as BarLogic

// Desktop Edit Mode's pointer layer over one monitor's frame (P4-020): a
// click on a widget selects it, and dragging it drops it on any bar of this
// monitor (EditModeService.place). While dragging, the bar under the pointer
// shows its three sections and a marker where the widget would go: in the
// primary colour, or the error colour on a bar the widget does not fit, where
// the drop is refused. Every bar area is outlined, so empty bars can be
// found.
//
// It fills the frame window and is a sibling of `edges`, the four BarEdge
// items, so their x and y are in its coordinates.
Item {
    id: root

    required property var edges

    visible: EditModeService.active

    QtObject {
        id: drag

        property var host: null
        property bool active: false
        property point origin: Qt.point(0, 0)
        property point pos: Qt.point(0, 0)
        property string toEdge: ""
        property string section: ""
        property string before: ""
        property real at: 0
        property bool allowed: false

        readonly property string id: drag.host?.widget?.id ?? ""
        readonly property string type: drag.host?.widget?.type ?? ""
        readonly property string fromEdge: drag.host?.edge ?? ""

        function reset() {
            if (drag.host !== null)
                drag.host.dragged = false;
            drag.host = null;
            drag.active = false;
            drag.toEdge = "";
        }
    }

    function edgeItem(name: string): var {
        return root.edges.find(e => e.edge === name) ?? null;
    }

    function hostAt(x: real, y: real): var {
        for (const e of root.edges) {
            if (!e.visible)
                continue;
            const p = e.mapFromItem(root, x, y);
            const host = e.hostAt(p.x, p.y);
            if (host !== null)
                return host;
        }
        return null;
    }

    function updateTarget() {
        const rects = root.edges.filter(e => e.visible).map(e => {
            const p = e.mapToItem(root, 0, 0);
            return { edge: e.edge, x: p.x, y: p.y, width: e.width, height: e.height };
        });
        const edge = Logic.barAt(rects, drag.pos.x, drag.pos.y, Logic.REACH);
        const item = root.edgeItem(edge);
        if (item === null) {
            drag.toEdge = "";
            return;
        }
        const p = item.mapFromItem(root, drag.pos.x, drag.pos.y);
        const t = item.vertical ? p.y : p.x;
        const section = Logic.sectionAt(t, item.length);
        const point = Logic.dropPoint(item.sectionHosts(section, drag.id), t, item.sectionAnchor(section));
        drag.toEdge = edge;
        drag.section = section;
        drag.before = point.before;
        drag.at = point.at;
        drag.allowed = BarLogic.typesFor(edge).includes(drag.type);
    }

    // Outline of every bar area.
    Repeater {
        model: root.edges

        delegate: Rectangle {
            id: outline

            required property var modelData

            visible: outline.modelData.visible
            x: outline.modelData.x + 2
            y: outline.modelData.y + 2
            width: outline.modelData.width - 4
            height: outline.modelData.height - 4
            radius: ThemeService.radiusSm
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(ThemeService.primary.r, ThemeService.primary.g, ThemeService.primary.b, drag.active && drag.toEdge === outline.modelData.edge ? 0.9 : 0.35)
        }
    }

    // The three sections of the bar under the pointer.
    Repeater {
        model: drag.active && drag.toEdge !== "" ? ["start", "center", "end"] : []

        delegate: Rectangle {
            id: zone

            required property string modelData
            required property int index

            readonly property var bar: root.edgeItem(drag.toEdge)
            readonly property point origin: zone.bar ? Qt.point(zone.bar.x, zone.bar.y) : Qt.point(0, 0)
            readonly property real third: (zone.bar?.length ?? 0) / 3

            x: zone.origin.x + (zone.bar?.vertical ? 0 : zone.index * zone.third)
            y: zone.origin.y + (zone.bar?.vertical ? zone.index * zone.third : 0)
            width: zone.bar?.vertical ? zone.bar.width : zone.third
            height: zone.bar?.vertical ? zone.third : (zone.bar?.height ?? 0)
            color: drag.allowed ? ThemeService.primary : ThemeService.error
            opacity: zone.modelData === drag.section ? 0.18 : 0.06
        }
    }

    // Where the widget would go.
    Rectangle {
        readonly property var bar: root.edgeItem(drag.toEdge)
        readonly property point origin: bar ? Qt.point(bar.x, bar.y) : Qt.point(0, 0)

        visible: drag.active && bar !== null
        x: bar?.vertical ? origin.x + 4 : origin.x + drag.at - 2
        y: bar?.vertical ? origin.y + drag.at - 2 : origin.y + 4
        width: bar?.vertical ? bar.width - 8 : 4
        height: bar?.vertical ? 4 : (bar?.height ?? 8) - 8
        radius: 2
        color: drag.allowed ? ThemeService.primary : ThemeService.error
    }

    // The dragged widget's name, under the pointer.
    Rectangle {
        visible: drag.active
        x: drag.pos.x + ThemeService.spacingMd
        y: drag.pos.y + ThemeService.spacingMd
        width: ghostText.implicitWidth + 2 * ThemeService.spacingMd
        height: ghostText.implicitHeight + ThemeService.spacing
        radius: height / 2
        color: ThemeService.surfaceElevated
        border.width: 2
        border.color: drag.toEdge !== "" && !drag.allowed ? ThemeService.error : ThemeService.primary

        TextLabel {
            id: ghostText

            anchors.centerIn: parent
            text: !drag.active ? ""
                : drag.toEdge !== "" && !drag.allowed
                ? TranslationService.tr("edit.notHere", { widget: TranslationService.tr(`settings.widget.${drag.type}`) })
                : TranslationService.tr(`settings.widget.${drag.type}`)
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.ArrowCursor

        onPressed: mouse => {
            const host = root.hostAt(mouse.x, mouse.y);
            drag.reset();
            if (host === null)
                return;
            EditModeService.select(host.edge, host.widget.id);
            drag.host = host;
            drag.origin = Qt.point(mouse.x, mouse.y);
        }

        onPositionChanged: mouse => {
            if (drag.host === null)
                return;
            drag.pos = Qt.point(mouse.x, mouse.y);
            if (!drag.active && Math.hypot(mouse.x - drag.origin.x, mouse.y - drag.origin.y) >= Logic.DRAG_THRESHOLD) {
                drag.active = true;
                drag.host.dragged = true;
            }
            if (drag.active)
                root.updateTarget();
        }

        onReleased: {
            // A refused drop (a bar it does not fit) leaves its reason in
            // EditModeService.message.
            if (drag.active && drag.toEdge !== "")
                EditModeService.place(drag.fromEdge, drag.id, drag.toEdge, drag.section, drag.before);
            drag.reset();
        }

        onCanceled: drag.reset()
    }
}
