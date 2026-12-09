pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.services.config
import qs.services.network
import qs.services.theme
import "networkWidgetLogic.js" as Logic

// Connection in the bar (COMPONENT_SPECS.md §14): its type, a warning when it has no
// Internet, and the VPN. Hovering opens the network dashboard and a click pins it.
//
// Settings: vpn - whether a connected VPN is shown (default true).
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        NetworkDashboard {}
    }

    readonly property bool vpn: (root.settings?.vpn ?? true) && NetworkService.vpns.some(v => v.connected)
    readonly property bool problem: Logic.hasProblem(NetworkService.primary, NetworkService.connectivity)

    width: grid.implicitWidth
    height: grid.implicitHeight

    Accessible.role: Accessible.Indicator
    Accessible.name: TranslationService.tr(Logic.stateKey(NetworkService.status, NetworkService.primary, NetworkService.connectivity))

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            name: Logic.icon(NetworkService.primary, NetworkService.wifi)
            size: "md"
            tone: "bar"
        }

        Icon {
            visible: root.problem
            name: "warning"
            size: "md"
            tone: "warning"
        }

        Icon {
            visible: root.vpn
            name: "vpn"
            size: "md"
            tone: "bar"
        }
    }
}
