pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.icons
import qs.components.motion
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.tray

// System tray (COMPONENT_SPECS.md §23): one icon per item of TrayService.
//
// - Left click: the item's primary action, or its menu when the item is only a
//   menu. Middle click: its secondary action. Right click: its menu, as this
//   widget's panel (TrayMenu). Wheel: scroll, sent to the item.
// - An item that needs attention has a marked background.
// - Items hidden by the user (tray.hidden) or passive ones (unless
//   tray.showPassive) stay behind a chevron that shows them; each menu can
//   hide or show its item.
// - No items: the widget takes no space.
//
// Settings: none (tray.hidden and tray.showPassive are global).
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null
    // Its own buttons show hover and press (WidgetHost).
    readonly property bool hoverBackdrop: false
    property string widgetId: ""

    // The item whose menu the panel shows.
    property string menuKey: ""
    property bool expanded: false

    property Component panel: Component {
        TrayMenu {
            itemKey: root.menuKey
            onDone: PanelService.close(root.widgetId)
        }
    }
    readonly property bool panelOnHover: false
    readonly property bool panelOnClick: false

    readonly property var items: TrayService.items
    readonly property var listed: root.items.filter(i => i.shown || root.expanded)
    readonly property bool hasMore: root.items.some(i => !i.shown)
    readonly property int iconPixels: Math.round(ThemeService.textSize * 1.7)
    readonly property int cell: root.iconPixels + ThemeService.spacingSm

    function openMenu(key: string) {
        root.menuKey = key;
        PanelService.open(root.widgetId, root.screenScope?.name ?? "", "pinned");
    }

    width: root.items.length === 0 ? 0 : grid.implicitWidth
    height: root.items.length === 0 ? 0 : grid.implicitHeight

    Accessible.role: Accessible.List
    Accessible.name: TranslationService.tr("tray.title")

    onHasMoreChanged: {
        if (!root.hasMore)
            root.expanded = false;
    }

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm / 2
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Repeater {
            // Keyed by item, so a change of icon or state updates it in place.
            model: ScriptModel {
                values: root.listed.map(i => i.key)
            }

            delegate: Rectangle {
                id: cell

                required property string modelData
                readonly property var entry: root.items.find(i => i.key === cell.modelData) ?? null
                readonly property bool attention: cell.entry?.status === "needsAttention"

                width: root.cell
                height: root.cell
                radius: ThemeService.radiusSm
                color: hover.hovered ? ThemeService.surfaceHovered : cell.attention ? ThemeService.surfaceElevated : "transparent"
                border.width: cell.attention ? 1 : 0
                border.color: ThemeService.warning
                opacity: cell.entry?.shown ?? true ? 1 : ThemeService.disabledOpacity

                Accessible.role: Accessible.Button
                Accessible.name: cell.entry === null ? "" : (cell.entry.tooltipTitle || cell.entry.title || cell.entry.id)
                Accessible.description: cell.entry?.tooltipDescription ?? ""
                Accessible.onPressAction: TrayService.activate(cell.modelData)

                Behavior on color {
                    ColorFade {}
                }

                Image {
                    anchors.centerIn: parent
                    width: root.iconPixels
                    height: root.iconPixels
                    sourceSize.width: root.iconPixels
                    sourceSize.height: root.iconPixels
                    source: cell.entry?.icon ?? ""
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                    visible: status === Image.Ready
                }

                // An item without a usable icon.
                Icon {
                    anchors.centerIn: parent
                    name: "device"
                    size: "md"
                    tone: "muted"
                    visible: (cell.entry?.icon ?? "") === ""
                }

                HoverHandler {
                    id: hover

                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    gesturePolicy: TapHandler.ReleaseWithinBounds
                    onTapped: (point, button) => {
                        const e = cell.entry;
                        if (e === null)
                            return;
                        if (button === Qt.RightButton || (button === Qt.LeftButton && e.onlyMenu))
                            root.openMenu(e.key);
                        else if (button === Qt.MiddleButton)
                            TrayService.secondaryActivate(e.key);
                        else
                            TrayService.activate(e.key);
                    }
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const horizontal = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y);
                        TrayService.scroll(cell.modelData, horizontal ? event.angleDelta.x : event.angleDelta.y, horizontal);
                    }
                }
            }
        }

        // Shows or hides the items kept off the bar.
        Rectangle {
            visible: root.hasMore
            width: root.vertical ? root.cell : Math.round(root.cell * 0.7)
            height: root.vertical ? Math.round(root.cell * 0.7) : root.cell
            radius: ThemeService.radiusSm
            color: more.hovered ? ThemeService.surfaceHovered : "transparent"

            Accessible.role: Accessible.Button
            Accessible.name: TranslationService.tr(root.expanded ? "tray.less" : "tray.more")
            Accessible.onPressAction: root.expanded = !root.expanded

            Icon {
                anchors.centerIn: parent
                name: root.vertical ? (root.expanded ? "chevron-up" : "chevron-down") : (root.expanded ? "chevron-right" : "chevron-left")
                size: "sm"
                tone: "muted"
            }

            HoverHandler {
                id: more

                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                gesturePolicy: TapHandler.ReleaseWithinBounds
                onTapped: root.expanded = !root.expanded
            }
        }
    }
}
