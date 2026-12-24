pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.theme

// Application icons in rows for the dashboard tiles (P5-024): model
// [{ key, name, icon (image URL or ""), active }]; `named` puts each name
// under its icon. activated(entry) on a click, Enter or Space; the active one
// has a mark under it.
Flow {
    id: root

    property var model: []
    property bool named: false

    signal activated(var entry)

    readonly property int cell: Math.round(ThemeService.textSize * (root.named ? 4.6 : 2.8))

    spacing: ThemeService.spacingSm

    Repeater {
        model: root.model

        Item {
            id: app

            required property var modelData

            width: root.cell
            height: root.named ? root.cell + ThemeService.textSize : root.cell
            activeFocusOnTab: true

            Accessible.role: Accessible.Button
            Accessible.name: app.modelData.name
            Accessible.onPressAction: root.activated(app.modelData)

            Keys.onReturnPressed: root.activated(app.modelData)
            Keys.onEnterPressed: root.activated(app.modelData)
            Keys.onSpacePressed: root.activated(app.modelData)

            Rectangle {
                anchors.fill: parent
                radius: ThemeService.radius
                color: pointer.containsMouse ? ThemeService.surfaceHovered : "transparent"
            }

            FocusRing {
                shown: app.activeFocus
                radius: ThemeService.radius
            }

            Image {
                id: image

                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(root.cell * 0.18)
                width: Math.round(root.cell * (root.named ? 0.55 : 0.62))
                height: width
                source: app.modelData.icon
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }

            Icon {
                anchors.centerIn: image
                visible: app.modelData.icon === "" || image.status === Image.Error
                name: "app"
                size: "md"
            }

            Rectangle {
                visible: app.modelData.active
                anchors.horizontalCenter: parent.horizontalCenter
                y: image.y + image.height + 3
                width: image.width * 0.6
                height: 3
                radius: 1.5
                color: ThemeService.accent
            }

            TextLabel {
                visible: root.named
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: parent.width - 4
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                size: "sm"
                text: app.modelData.name
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activated(app.modelData)
            }
        }
    }
}
