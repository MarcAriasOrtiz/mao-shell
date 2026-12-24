import QtQuick
import "../dashboard"
import qs.services.config

// Dashboard tile (P5-026): one of the Control Center's toggles (`toggle`: a
// ControlToggles id) as one large switch filling the tile; filled while on,
// dimmed when its service or hardware is missing.
DashboardBlock {
    id: root

    property string toggle: ""
    readonly property var entry: toggles.find(root.toggle)

    clickable: false
    showHeader: false

    ControlToggles {
        id: toggles
    }

    TileButton {
        anchors.fill: parent
        enabled: root.entry?.available ?? false
        icon: root.entry?.icon ?? "unknown"
        iconSize: "lg"
        on: root.entry?.on ?? false
        text: root.entry === null ? "" : TranslationService.tr(root.entry.key)
        onClicked: toggles.toggle(root.toggle)
    }
}
