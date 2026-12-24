pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.tray

// Dashboard tile (P5-024): the system tray's icons (the shown ones), centred.
// A click activates the application, a middle click its secondary action,
// the wheel scrolls it. Their menus stay on the bar's tray.
DashboardBlock {
    id: root

    readonly property var items: TrayService.items.filter(i => i.shown)
    readonly property int cell: Math.round(ThemeService.textSize * 2.6)

    clickable: false
    icon: "apps"
    title: TranslationService.tr("tray.title")
    centerContent: true

    TextLabel {
        visible: root.items.length === 0
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr(TrayService.available ? "dashboard.tray.empty" : "dashboard.tray.unavailable")
    }

    Flow {
        id: icons

        readonly property int perRow: Math.max(1, Math.floor((root.areaWidth + spacing) / (root.cell + spacing)))

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.items.length, icons.perRow) * (root.cell + spacing) - spacing
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.items

            Rectangle {
                id: item

                required property var modelData

                width: root.cell
                height: root.cell
                radius: ThemeService.radius
                color: hover.hovered ? ThemeService.surfaceHovered : "transparent"
                activeFocusOnTab: true

                Accessible.role: Accessible.Button
                Accessible.name: item.modelData.tooltipTitle || item.modelData.title || item.modelData.id
                Accessible.description: item.modelData.tooltipDescription
                Accessible.onPressAction: TrayService.activate(item.modelData.key)

                Keys.onReturnPressed: TrayService.activate(item.modelData.key)
                Keys.onEnterPressed: TrayService.activate(item.modelData.key)
                Keys.onSpacePressed: TrayService.activate(item.modelData.key)

                FocusRing {
                    shown: item.activeFocus
                    radius: item.radius
                }

                Image {
                    id: image

                    anchors.centerIn: parent
                    width: Math.round(root.cell * 0.62)
                    height: width
                    sourceSize: Qt.size(width * 2, height * 2)
                    source: item.modelData.icon
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    visible: status === Image.Ready
                }

                Icon {
                    anchors.centerIn: parent
                    visible: !image.visible
                    name: "device"
                    size: "md"
                    tone: "muted"
                }

                HoverHandler {
                    id: hover

                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    gesturePolicy: TapHandler.ReleaseWithinBounds
                    onTapped: (point, button) => button === Qt.MiddleButton
                        ? TrayService.secondaryActivate(item.modelData.key) : TrayService.activate(item.modelData.key)
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const horizontal = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y);
                        TrayService.scroll(item.modelData.key, horizontal ? event.angleDelta.x : event.angleDelta.y, horizontal);
                    }
                }
            }
        }
    }
}
