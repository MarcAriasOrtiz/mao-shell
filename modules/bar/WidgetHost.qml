import Quickshell
import QtQuick
import qs.components.motion
import qs.services.config
import qs.services.layout
import qs.services.panels
import qs.services.theme
import "barLogic.js" as BarLogic

// Loads one widget and isolates its failures: a widget that fails to compile
// or instantiate is logged and takes no space, and the rest of the bar keeps
// working. The widget's root Item receives `settings` (merged with its
// defaults), `vertical` (left and right bars) and `screenScope`.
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
//
// In edit mode (EditModeService) panels do not open, the widget is outlined
// (filled when selected) and its clicks go to the bar's edit layer.
//
// Hover bulge (P5-002): under the pointer the widget rises a little toward the
// desktop, with the bar's swelling.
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

    // "loading", "active" or "failed".
    readonly property string status: d.status
    // The widget's panel content, or null.
    readonly property var panelComponent: d.instance?.panel ?? null
    readonly property bool panelOnHover: d.instance?.panelOnHover ?? true
    readonly property bool panelOnClick: d.instance?.panelOnClick ?? true
    readonly property bool hovered: hover.hovered
    readonly property bool editing: EditModeService.active
    readonly property bool selected: root.editing && EditModeService.selected?.id === root.widget.id
    // Faded while it is being dragged.
    property bool dragged: false

    readonly property real lift: liftHover.hovered && !root.editing
        ? BarLogic.bulge(ConfigService.values.bars?.hover, ThemeService.motion).lift : 0

    transform: Translate {
        id: rise

        x: root.edge === "left" ? root.lift : root.edge === "right" ? -root.lift : 0
        y: root.edge === "top" ? root.lift : root.edge === "bottom" ? -root.lift : 0

        Behavior on x {
            MoveAnimation {
                speed: "fast"
            }
        }

        Behavior on y {
            MoveAnimation {
                speed: "fast"
            }
        }
    }

    HoverHandler {
        id: liftHover
    }

    implicitWidth: d.instance ? d.instance.width : 0
    implicitHeight: d.instance ? d.instance.height : 0
    visible: d.instance !== null && d.instance.width > 0 && d.instance.height > 0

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
                settings: root.widget.settings,
                vertical: root.vertical,
                screenScope: root.screenScope
            });
            if (obj === null) {
                d.status = "failed";
                console.warn(log, `${d.where()} failed: createObject returned null`);
                return;
            }
            if (obj.widgetId !== undefined)
                obj.widgetId = root.widget.id;
            if (obj.room !== undefined)
                obj.room = Qt.binding(() => root.room);
            d.instance = obj;
            d.status = "active";
            console.debug(log, `${d.where()} active`);
        }
    }

    HoverHandler {
        id: hover

        enabled: root.panelComponent !== null && !root.editing
        onHoveredChanged: {
            if (hover.hovered && root.panelOnHover)
                PanelService.open(root.widget.id, root.screenScope?.name ?? "", "hover");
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
