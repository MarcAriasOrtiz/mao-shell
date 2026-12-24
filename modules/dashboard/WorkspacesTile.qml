pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.text
import "../bar/widgets"
import qs.services.applications
import qs.services.config
import qs.services.hyprland
import qs.services.panels
import qs.services.theme

// Dashboard tile (P5-024): the workspaces of the panel's monitor (`screen`),
// centred in the tile. Hidden without Hyprland.
//   2×1  the bar's workspace segments and the active window's title;
//   4×1, 2×2  the segments and, below them, the applications open on each
//        workspace, in groups by workspace; the active workspace's group is
//        wrapped in the accent colour.
// A click on an application focuses its window (the next one when it is
// already focused) and closes the panel.
DashboardBlock {
    id: root

    readonly property var settings: ConfigService.values.workspaces ?? ({})
    readonly property bool withApps: root.cells.width >= 4 || root.cells.height >= 2
    readonly property var groups: {
        if (!root.withApps)
            return [];
        const apps = HyprlandService.workspaceApps();
        return HyprlandService.workspacesFor(root.screen, 0)
            .filter(e => e.exists && (apps[e.id] ?? []).length > 0)
            .map(e => ({ entry: e, apps: apps[e.id] }));
    }
    readonly property int iconSize: Math.round(ThemeService.textSize * (root.cells.height >= 2 ? 2.2 : 1.7))

    clickable: false
    icon: "dashboard"
    title: TranslationService.tr("workspaces.label")

    Column {
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        spacing: ThemeService.spacingMd

        Workspaces {
            anchors.horizontalCenter: parent.horizontalCenter
            settings: root.settings
            screenScope: ({ name: root.screen })
        }

        TextLabel {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideMiddle
            visible: !root.withApps && text !== ""
            size: "sm"
            tone: "muted"
            text: HyprlandService.windowTitle(root.screen)
        }

        TextLabel {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: root.withApps && root.groups.length === 0
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("dashboard.workspaces.none")
        }

        // The groups, centred as a block (a second row starts at its left).
        Flow {
            id: groupFlow

            readonly property real naturalWidth: {
                let total = 0;
                for (const g of root.groups)
                    total += g.apps.length * (root.iconSize + 4) - 4 + ThemeService.spacingSm * 2;
                return total + Math.max(0, root.groups.length - 1) * spacing;
            }

            visible: root.withApps
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, groupFlow.naturalWidth)
            spacing: ThemeService.spacingSm

            Repeater {
                model: root.groups

                Rectangle {
                    id: group

                    required property var modelData

                    width: row.width + ThemeService.spacingSm * 2
                    height: row.height + ThemeService.spacingSm * 2
                    radius: ThemeService.radius
                    color: group.modelData.entry.active ? Qt.alpha(ThemeService.accent, 0.12) : "transparent"
                    border.width: group.modelData.entry.active ? 2 : 0
                    border.color: group.modelData.entry.urgent ? ThemeService.error : ThemeService.accent

                    Accessible.role: Accessible.Grouping
                    Accessible.name: TranslationService.tr("dashboard.workspaces.card", { name: group.modelData.entry.label, n: group.modelData.apps.length })

                    Row {
                        id: row

                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: group.modelData.apps

                            Item {
                                id: app

                                required property var modelData

                                readonly property string iconUrl: ApplicationService.applicationIcon(app.modelData.appId)

                                width: root.iconSize
                                height: root.iconSize
                                activeFocusOnTab: true

                                Accessible.role: Accessible.Button
                                Accessible.name: ApplicationService.applicationName(app.modelData.appId) || app.modelData.appId
                                Accessible.onPressAction: app.open()

                                Keys.onReturnPressed: app.open()
                                Keys.onEnterPressed: app.open()
                                Keys.onSpacePressed: app.open()

                                function open() {
                                    if (HyprlandService.focusApp(app.modelData))
                                        PanelService.close("dashboard");
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -2
                                    radius: ThemeService.radius
                                    color: appPointer.containsMouse ? ThemeService.surfaceHovered : "transparent"
                                }

                                FocusRing {
                                    shown: app.activeFocus
                                    radius: ThemeService.radius
                                }

                                Image {
                                    id: image

                                    anchors.fill: parent
                                    source: app.iconUrl
                                    sourceSize: Qt.size(width * 2, height * 2)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    visible: app.iconUrl === "" || image.status === Image.Error
                                    name: "app"
                                    size: "sm"
                                }

                                Rectangle {
                                    visible: app.modelData.active
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.bottom
                                    anchors.topMargin: 1
                                    width: parent.width * 0.5
                                    height: 2
                                    radius: 1
                                    color: ThemeService.text
                                }

                                MouseArea {
                                    id: appPointer

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: app.open()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
