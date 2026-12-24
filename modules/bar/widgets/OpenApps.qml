pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.icons
import qs.components.motion
import qs.services.applications
import qs.services.config
import qs.services.panels
import qs.services.theme
import "../../../services/applications/windowLogic.js" as Logic

// Open applications (P5-009, COMPONENT_SPECS.md §9.3): an icon for each
// running program (WindowService), from its desktop entry. A click focuses
// it, or its next window when it is already focused; the focused one has a
// long mark under it and the others a dot per window (up to three), so it is
// told by shape. Hovering shows the windows of the icon under the pointer
// (OpenAppsCard) and a right click pins them; a middle click closes the
// application's windows after a confirmation, only with `middleClose`.
// Icons grow in and out as windows open and close, and the others make room.
// Without windows (or Wayland) it takes no space.
//
// Its options are settings of their own (Settings → Open applications):
//   openApps.thisMonitor - only the windows on this bar's monitor;
//   openApps.grouped     - one icon per application, else one per window;
//   openApps.middleClose - a middle click closes (after a confirmation);
//   openApps.iconSize    - icon size, percent of the bar's thickness.
//
// Settings: none.
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null
    property string edge: "top"

    readonly property var options: ConfigService.values.openApps ?? ({})
    readonly property var groups: WindowService.groups((root.options.thisMonitor ?? true) ? (root.screenScope?.name ?? "") : "", root.options.grouped ?? true)
    // The group the panel shows: the last one hovered.
    property string hoveredKey: ""
    readonly property var shownGroup: root.groups.find(g => g.key === root.hoveredKey) ?? root.groups[0] ?? null
    // Icon size: a share of the bar's thickness (openApps.iconSize, percent).
    readonly property int thickness: root.edge === "top" ? ThemeService.barThicknessTop : ThemeService.barThickness
    readonly property int iconSize: Math.round(root.thickness * Math.max(40, Math.min(100, Number(root.options.iconSize) || 70)) / 100)
    // A cell: as thick as the bar, the icon's size plus room along it.
    readonly property int cellLength: root.iconSize + 8

    property Component panel: Component {
        OpenAppsCard {
            group: root.shownGroup
        }
    }
    readonly property bool panelOnClick: false
    property string widgetId: ""

    // The pending close confirmation: { id, ids }.
    property var closing: null

    function requestClose(group) {
        if (!(root.options.middleClose ?? false) || group === null)
            return;
        const id = PanelService.confirm({
            title: TranslationService.tr("openApps.close.title", { name: root.nameOf(group.appId) }),
            message: TranslationService.tr("openApps.close.message", { n: group.windows.length }),
            confirmText: TranslationService.tr("openApps.close.confirm"),
            icon: "close",
            destructive: true
        });
        if (id !== 0)
            root.closing = { id: id, ids: group.windows.map(w => w.id) };
    }

    function nameOf(appId: string): string {
        return ApplicationService.applicationName(appId) || Logic.fallbackName(appId) || TranslationService.tr("openApps.unknown");
    }

    width: root.groups.length === 0 ? 0 : root.vertical ? root.thickness : view.contentWidth
    height: root.groups.length === 0 ? 0 : root.vertical ? view.contentHeight : root.thickness

    Connections {
        target: PanelService

        function onAnswered(id: int, accepted: bool) {
            if (root.closing === null || root.closing.id !== id)
                return;
            if (accepted)
                WindowService.close(root.closing.ids);
            root.closing = null;
        }
    }

    ListView {
        id: view

        anchors.fill: parent
        orientation: root.vertical ? ListView.Vertical : ListView.Horizontal
        interactive: false
        spacing: 0

        // By key, so a window opening does not rebuild the other icons.
        model: ScriptModel {
            values: root.groups.map(g => g.key)
        }

        add: Transition {
            enabled: ThemeService.moving

            NumberAnimation {
                property: "scale"
                from: 0.3
                to: 1
                duration: ThemeService.durationSlow
                easing.type: ThemeService.easingElastic
                easing.overshoot: ThemeService.elasticOvershoot
            }
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: ThemeService.durationNormal
            }
        }
        remove: Transition {
            enabled: ThemeService.moving

            NumberAnimation {
                property: "scale"
                to: 0.3
                duration: ThemeService.durationNormal
                easing.type: ThemeService.easingExit
            }
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: ThemeService.durationNormal
            }
        }
        displaced: Transition {
            enabled: ThemeService.moving

            NumberAnimation {
                properties: "x,y"
                duration: ThemeService.durationNormal
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                properties: "scale,opacity"
                to: 1
                duration: ThemeService.durationNormal
            }
        }

        delegate: Item {
            id: cell

            required property string modelData
            readonly property var current: root.groups.find(g => g.key === cell.modelData) ?? null
            // Kept while the icon goes away.
            property var lastGroup: null
            readonly property var group: cell.current ?? cell.lastGroup
            readonly property string iconSource: ApplicationService.applicationIcon(cell.group?.appId ?? "")
            readonly property bool active: cell.group?.active ?? false
            readonly property int count: cell.group?.windows.length ?? 0

            onCurrentChanged: {
                if (cell.current !== null)
                    cell.lastGroup = cell.current;
            }
            Component.onCompleted: cell.lastGroup = cell.current

            width: root.vertical ? root.thickness : root.cellLength
            height: root.vertical ? root.cellLength : root.thickness

            Accessible.role: Accessible.Button
            Accessible.name: root.nameOf(cell.group?.appId ?? "") + (cell.active ? `, ${TranslationService.tr("openApps.focused")}` : "")
            Accessible.onPressAction: WindowService.focusGroup(cell.group)

            Image {
                id: image

                anchors.centerIn: parent
                width: root.iconSize
                height: width
                source: cell.iconSource
                sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                opacity: cell.active || hover.hovered ? 1 : 0.75

                Behavior on opacity {
                    FadeAnimation {}
                }
            }

            Icon {
                anchors.centerIn: parent
                visible: cell.iconSource === "" || image.status === Image.Error
                name: "app"
                size: "md"
                tone: cell.active ? "normal" : "muted"
            }

            // The focused one: a long mark; the others: a dot per window.
            Row {
                anchors.horizontalCenter: root.vertical ? undefined : parent.horizontalCenter
                anchors.bottom: root.vertical ? undefined : parent.bottom
                anchors.verticalCenter: root.vertical ? parent.verticalCenter : undefined
                anchors.left: root.vertical ? parent.left : undefined
                anchors.bottomMargin: 1
                anchors.leftMargin: 1
                rotation: root.vertical ? 90 : 0
                spacing: 2

                Repeater {
                    model: cell.active ? 1 : Math.min(cell.count, 3)

                    Rectangle {
                        width: cell.active ? Math.round(root.cellLength * 0.45) : 3
                        height: 3
                        radius: 1.5
                        color: cell.active ? ThemeService.primary : ThemeService.textMuted

                        Behavior on width {
                            ElasticAnimation {
                                speed: "fast"
                            }
                        }
                    }
                }
            }

            HoverHandler {
                id: hover

                onHoveredChanged: {
                    if (hover.hovered)
                        root.hoveredKey = cell.modelData;
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        PanelService.toggle(root.widgetId, root.screenScope?.name ?? "");
                    else if (mouse.button === Qt.MiddleButton)
                        root.requestClose(cell.group);
                    else
                        WindowService.focusGroup(cell.group);
                }
            }
        }
    }
}
