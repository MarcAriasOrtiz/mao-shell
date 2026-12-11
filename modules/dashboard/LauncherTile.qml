import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme

// Dashboard tile (P5-024): a search field that opens the launcher, centred
// in the tile; as tall as the tile allows, within reason.
DashboardBlock {
    id: root

    clickable: false
    showHeader: false

    function open() {
        PanelService.openLauncher("", root.screen);
    }

    Rectangle {
        id: field

        anchors.centerIn: parent
        width: parent.width
        height: Math.min(parent.height, Math.round(ThemeService.textSize * 3.2))
        radius: height / 2
        color: pointer.containsMouse ? ThemeService.surfaceHovered : ThemeService.surface
        border.width: 1
        border.color: field.activeFocus ? ThemeService.borderFocused : ThemeService.border
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: TranslationService.tr("dashboard.launcher.placeholder")
        Accessible.onPressAction: root.open()

        Keys.onReturnPressed: root.open()
        Keys.onEnterPressed: root.open()
        Keys.onSpacePressed: root.open()

        FocusRing {
            shown: field.activeFocus
            radius: field.radius
        }

        Icon {
            id: searchIcon

            anchors.left: parent.left
            anchors.leftMargin: ThemeService.spacingMd
            anchors.verticalCenter: parent.verticalCenter
            name: "search"
            size: "md"
            tone: "muted"
        }

        TextLabel {
            anchors.left: searchIcon.right
            anchors.leftMargin: ThemeService.spacingSm
            anchors.right: parent.right
            anchors.rightMargin: ThemeService.spacingMd
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            tone: "muted"
            text: TranslationService.tr("dashboard.launcher.placeholder")
        }

        MouseArea {
            id: pointer

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.open()
        }
    }
}
