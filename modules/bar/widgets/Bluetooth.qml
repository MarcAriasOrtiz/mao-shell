pragma ComponentBehavior: Bound

import QtQuick
import qs.components.motion
import qs.components.icons
import qs.components.text
import qs.services.bluetooth
import qs.services.config
import qs.services.theme
import "bluetoothWidgetLogic.js" as Logic

// Bluetooth in the bar (COMPONENT_SPECS.md §15.2): off, on, or connected. Hovering
// opens its dashboard and a click pins it; neither turns Bluetooth on or off.
//
// Settings: count - how many devices are connected, when more than one (default true).
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        BluetoothDashboard {}
    }

    readonly property int connected: BluetoothService.connectedCount

    width: grid.implicitWidth
    height: grid.implicitHeight

    Accessible.role: Accessible.Indicator
    Accessible.name: `${TranslationService.tr("bluetooth.title")}: ${TranslationService.tr(Logic.stateKey(BluetoothService.status, BluetoothService.adapter, root.connected))}`

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            name: Logic.icon(BluetoothService.adapter, root.connected)
            size: "md"
            tone: "bar"
        }

        SmoothNumber {
            id: connectedShown

            target: root.connected
            running: root.visible
        }

        TextLabel {
            visible: (root.settings?.count ?? true) && root.connected > 1
            text: Math.round(connectedShown.value)
            mono: true
        }
    }
}
