import QtQuick
import qs.services.config
import qs.services.notifications

// Dashboard tile (P5-024): Do Not Disturb as one large switch filling the
// tile; filled while it is on. Its state changes only when the service
// reports it.
DashboardBlock {
    id: root

    clickable: false
    showHeader: false

    TileButton {
        anchors.fill: parent
        icon: DoNotDisturbService.active ? "bell-off" : "bell"
        iconSize: "lg"
        on: DoNotDisturbService.active
        text: TranslationService.tr("dnd.title")
        onClicked: DoNotDisturbService.active ? DoNotDisturbService.turnOff() : DoNotDisturbService.turnOn()
    }
}
