import QtQuick
import qs.components.icons
import qs.services.config
import qs.services.panels

// Button that opens the power menu (COMPONENT_SPECS.md §18, P5-006) on this
// monitor; top left in the default layout. A click toggles it; hovering does
// nothing.
//
// Settings: none.
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    // Hover and press feedback from WidgetHost.
    readonly property bool clickable: true
    readonly property bool open: PanelService.activeName === "power-menu" && PanelService.activeScreen === (root.screenScope?.name ?? "")

    width: icon.width + 8
    height: icon.height + 8

    Accessible.role: Accessible.Button
    Accessible.name: TranslationService.tr("launcher.action.powerMenu")
    Accessible.onPressAction: PanelService.toggle("power-menu", root.screenScope?.name ?? "")

    Icon {
        id: icon

        anchors.centerIn: parent
        name: "power"
        size: "md"
        tone: root.open ? "primary" : "normal"
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: PanelService.toggle("power-menu", root.screenScope?.name ?? "")
    }
}
