import Quickshell
import QtQuick
import qs.components.motion
import qs.services.config
import qs.services.layout
import qs.services.panels
import qs.services.theme

// Loads one widget and isolates its failures: a widget that fails to compile
// or instantiate is logged and takes no space, and the rest of the bar keeps
// working. The widget's root Item receives `settings` (its type's shared
// group, then its own settings merged with its
// defaults), `vertical` (left and right bars) and `screenScope`.
//
// A widget that declares `property string edge` receives its bar's edge
// (top, bottom, left or right).
//
// A widget that declares `property real room` receives the length its bar
// section can give it (Infinity when unlimited), to shrink or hide itself. Its
// length along the bar is its width (height on a vertical bar); a widget
// with length 0 takes no space.
//
// A widget that declares `property Component panel` gets a panel named after
// its id: hovering the widget opens it as a contextual "hover" panel (unless
// the widget sets `panelOnHover: false`) and a click toggles it "pinned"
// (PanelService). A widget that handles its own clicks sets
// `panelOnClick: false` and opens the panel itself; it may declare
// `property string widgetId` to receive the id its panel is named after.
// A widget that opens a module's panel (PanelService.registerPanel) declares
// `readonly property string panelName` so that panel grows out of it, and
// `readonly property bool panelOnHover: true` when hovering opens it too.
//
// Hover and press feedback (P5-003): a clickable widget (one with a panel, or
// one that declares `readonly property bool clickable: true`) gets a soft
// backdrop while the pointer is over it, unless it declares
// `hoverBackdrop: false` because its own buttons show it, and shrinks a little
// while pressed.
//
// In edit mode (EditModeService) panels do not open, the widget is outlined
// (filled when selected) and its clicks go to the bar's edit layer.
Item {
    id: root

    // Normalized entry from widgetRegistry.normalize: { type, id, section, settings, path }.
    required property var widget
    required property bool vertical
    required property var screenScope
    // "top", "bottom", "left" or "right".
    property string edge: "top"
    // Length along the bar that this widget may use; set by BarEdge.
    property real room: Infinity

    // The widget's own settings over its type's shared group (registry
    // `shared`, a configuration group with a Settings section).
    readonly property var settings: root.widget.shared ? Object.assign({}, ConfigService.values[root.widget.shared] ?? {}, root.widget.settings) : root.widget.settings

    // "loading", "active" or "failed".
    readonly property string status: d.status
    // The widget's panel content, or null.
    readonly property var panelComponent: d.instance?.panel ?? null
    readonly property bool panelOnHover: d.instance?.panelOnHover ?? true
    readonly property bool panelOnClick: d.instance?.panelOnClick ?? true
    // The panel name this widget is found by (BarEdge.findHost): its id, or
    // the module panel it opens (`readonly property string panelName`).
    readonly property string panelName: d.instance?.panelName ?? root.widget.id
    readonly property bool hovered: hover.hovered
    readonly property bool clickable: root.panelComponent !== null || (d.instance?.clickable ?? false)
    readonly property bool backdrop: root.clickable && (d.instance?.hoverBackdrop ?? true)
    readonly property bool editing: EditModeService.active
    readonly property bool selected: root.editing && EditModeService.selected?.id === root.widget.id
    // Faded while it is being dragged.
    property bool dragged: false

    implicitWidth: d.instance ? d.instance.width : 0
    implicitHeight: d.instance ? d.instance.height : 0
    // Whether the widget takes space; it grows in when this turns true (not
    // when its whole bar is shown again).
    readonly property bool present: d.instance !== null && d.instance.width > 0 && d.instance.height > 0
    visible: root.present
    // Pressed (shrinks a little) and appearing (grows and fades in).
    property real pressScale: press.active ? 0.92 : 1
    property real appear: 1
    scale: root.pressScale * (0.6 + 0.4 * root.appear)
    opacity: root.appear

    Behavior on pressScale {
        enabled: root.visible

        ElasticAnimation {
            speed: "fast"
        }
    }

    ElasticAnimation {
        id: appearing

        target: root
        property: "appear"
        from: 0
        to: 1
    }

    onPresentChanged: {
        if (root.present && ThemeService.moving)
            appearing.restart();
        else if (!root.present) {
            appearing.stop();
            root.appear = 1;
        }
    }

    QtObject {
        id: d

        property string status: "loading"
        property var instance: null
        property var component: null
        property bool alive: true

        function where(): string {
            return `widget "${root.widget.id}" (${root.widget.type}) on "${root.screenScope?.name ?? ""}"`;
        }

        function finish() {
            if (!d.alive || d.instance !== null || d.component === null || d.component.status === Component.Loading)
                return;
            if (d.component.status === Component.Error) {
                d.status = "failed";
                console.warn(log, `${d.where()} failed: ${d.component.errorString().trim()}`);
                return;
            }
            const obj = d.component.createObject(root, {
                settings: root.settings,
                vertical: root.vertical,
                screenScope: root.screenScope
            });
            if (obj === null) {
                d.status = "failed";
                console.warn(log, `${d.where()} failed: createObject returned null`);
                return;
            }
            obj.settings = Qt.binding(() => root.settings);
            if (obj.widgetId !== undefined)
                obj.widgetId = root.widget.id;
            if (obj.room !== undefined)
                obj.room = Qt.binding(() => root.room);
            if (obj.edge !== undefined)
                obj.edge = Qt.binding(() => root.edge);
            d.instance = obj;
            d.status = "active";
            console.debug(log, `${d.where()} active`);
        }
    }

    HoverHandler {
        id: hover

        enabled: root.clickable && !root.editing
        onHoveredChanged: {
            // A module's panel only when the widget says so.
            if (hover.hovered && (root.panelComponent !== null ? root.panelOnHover : d.instance?.panelOnHover === true))
                PanelService.open(root.panelComponent !== null ? root.widget.id : root.panelName, root.screenScope?.name ?? "", "hover");
        }
    }

    // Sees presses that the widget's own MouseArea takes.
    PointHandler {
        id: press

        enabled: root.clickable && !root.editing
    }

    // Hover backdrop, under the widget.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -ThemeService.spacingSm / 2
        z: -1
        radius: ThemeService.radiusSm
        color: ThemeService.surfaceHovered
        opacity: root.backdrop && hover.hovered && !root.editing ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            FadeAnimation {}
        }
    }

    TapHandler {
        enabled: root.panelComponent !== null && root.panelOnClick && !root.editing
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: PanelService.toggle(root.widget.id, root.screenScope?.name ?? "")
    }

    // Edit mode outline, over the widget.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -ThemeService.spacingSm / 2
        z: 10
        visible: root.editing
        radius: ThemeService.radiusSm
        color: root.selected ? Qt.rgba(ThemeService.primary.r, ThemeService.primary.g, ThemeService.primary.b, 0.25) : "transparent"
        border.width: root.selected ? 2 : 1
        border.color: root.selected ? ThemeService.primary : ThemeService.textMuted
        opacity: root.dragged ? 0.4 : 1
    }

    LoggingCategory {
        id: log
        name: "mao.modules.bar"
        defaultLogLevel: LoggingCategory.Info
    }

    Component.onCompleted: {
        d.component = Qt.createComponent(`file://${Quickshell.shellPath(root.widget.path)}`, Component.Asynchronous);
        if (d.component.status === Component.Loading)
            d.component.statusChanged.connect(d.finish);
        else
            d.finish();
    }

    Component.onDestruction: d.alive = false
}
