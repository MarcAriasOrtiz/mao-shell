import QtQuick
import qs.services.config
import qs.services.session

// Dashboard tile (P5-024): keep the screen awake, as one large switch
// filling the tile; filled while it is on. Dimmed when the idle inhibitor is
// not available.
DashboardBlock {
    id: root

    clickable: false
    showHeader: false

    TileButton {
        anchors.fill: parent
        enabled: IdleInhibitService.available
        icon: IdleInhibitService.active ? "coffee" : "coffee-off"
        iconSize: "lg"
        on: IdleInhibitService.active
        text: TranslationService.tr("dashboard.tile.keepAwake")
        onClicked: IdleInhibitService.toggle()
    }
}
