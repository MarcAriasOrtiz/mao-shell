import QtQuick
import qs.services.config
import qs.services.panels
import qs.services.system

// Disk cleanup button (COMPONENT_SPECS.md §42, P7-001): what can be freed
// beside the icon (only the icon on a vertical bar). Hovering opens the
// cleanup (the module panel "cleanup"), and a click keeps it open.
// Measured a minute after the start and every six hours; opening the cleanup
// measures again.
//
// Settings: none.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null

    // Hover and press feedback, and the panel that grows out of it (WidgetHost).
    readonly property bool clickable: true
    readonly property string panelName: "cleanup"
    readonly property bool panelOnHover: true
    readonly property string amount: CleanupService.status === "ready" ? CleanupService.formatSize(CleanupService.total) : ""

    icon: "drive"
    tone: PanelService.activeName === "cleanup" && PanelService.activeScreen === (root.screenScope?.name ?? "") ? "primary" : "bar"
    text: root.vertical ? "" : root.amount
    label: root.amount === "" ? TranslationService.tr("cleanup.title")
        : `${TranslationService.tr("cleanup.title")}: ${root.amount} ${TranslationService.tr("cleanup.canFree")}`

    onClicked: PanelService.toggle("cleanup", root.screenScope?.name ?? "")

    // Not among everything else that starts.
    Timer {
        id: measure

        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            measure.interval = 21600000;
            CleanupService.refresh(600000);
        }
    }
}
