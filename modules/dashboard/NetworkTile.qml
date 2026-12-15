pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.network
import qs.services.panels
import qs.services.theme
import "dashboardLogic.js" as Logic
import "../bar/widgets/networkWidgetLogic.js" as NetworkText
import "../control-center/controlLogic.js" as Control

// Dashboard tile (P5-024): the main connection, its state and address. A
// click opens the network dashboard as a subpanel.
DashboardBlock {
    id: root


    icon: NetworkText.icon(NetworkService.primary, NetworkService.wifi)
    title: TranslationService.tr("network.title")
    note: root.narrow ? "" : Control.backend("network", NetworkService.status === "ready")
    onClicked: PanelService.openSubpanel("network")

    centerContent: true

    Column {
        width: parent.width
        spacing: 2

        TextLabel {
            width: parent.width
            elide: Text.ElideRight
            size: root.narrow ? "normal" : "lg"
            text: NetworkService.primary === null ? TranslationService.tr(NetworkText.stateKey(NetworkService.status, null, NetworkService.connectivity))
                : NetworkService.displayName(NetworkService.primaryId, NetworkService.primary.name)
        }

        TextLabel {
            width: parent.width
            elide: Text.ElideRight
            wrapMode: root.size === "small" ? Text.Wrap : Text.NoWrap
            maximumLineCount: 2
            size: root.narrow ? "sm" : "normal"
            tone: "muted"
            visible: NetworkService.primary !== null
            text: [TranslationService.tr(NetworkText.stateKey(NetworkService.status, NetworkService.primary, NetworkService.connectivity)),
                Logic.address(NetworkService.primary),
                NetworkService.vpns.length > 0 ? "VPN" : ""].filter(t => t !== "").join(" · ")
        }
    }
}
