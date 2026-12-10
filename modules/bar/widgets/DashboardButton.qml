import QtQuick
import qs.components.icons
import qs.services.config
import qs.services.panels

// Button that opens the General Dashboard (COMPONENT_SPECS.md §21.1) on this
// monitor, growing out of it; on the right bar by default. A click toggles
// it; hovering does nothing.
//
// Settings: none.
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    // Hover and press feedback from WidgetHost.
    readonly property bool clickable: true
    // The dashboard panel grows out of this button (WidgetHost.panelName).
    readonly property string panelName: "dashboard"
    readonly property bool open: PanelService.activeName === "dashboard" && PanelService.activeScreen === (root.screenScope?.name ?? "")

    width: icon.width + 8
    height: icon.height + 8

    Accessible.role: Accessible.Button
    Accessible.name: TranslationService.tr("dashboard.title")
    Accessible.onPressAction: PanelService.toggle("dashboard", root.screenScope?.name ?? "")

    Icon {
        id: icon

        anchors.centerIn: parent
        name: "dashboard"
        size: "md"
        tone: root.open ? "primary" : "bar"
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: PanelService.toggle("dashboard", root.screenScope?.name ?? "")
    }
}
