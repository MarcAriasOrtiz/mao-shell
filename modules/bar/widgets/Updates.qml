pragma ComponentBehavior: Bound

import QtQuick
import qs.components.motion
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.updates
import "updatesWidgetLogic.js" as Logic

// Pending updates in the bar (COMPONENT_SPECS.md §17.2): always an icon, and the count
// when there are any. Hovering opens the details; a click opens a terminal to
// review and install them. If the terminal cannot be opened, the details say why.
//
// Settings: none.
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        UpdatesDashboard {}
    }

    readonly property string updateState: Logic.state(UpdateService.status, UpdateService.checkFailed, UpdateService.count, UpdateService.lastCheck)

    width: grid.implicitWidth
    height: grid.implicitHeight

    Accessible.role: Accessible.Button
    Accessible.name: TranslationService.tr(`updates.state.${root.updateState}`, { n: UpdateService.count })
    Accessible.description: TranslationService.tr("updates.open")
    Accessible.onPressAction: UpdateService.openTerminal()

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            name: Logic.icon(root.updateState)
            tone: Logic.tone(root.updateState)
            size: "md"
        }

        SmoothNumber {
            id: countShown

            target: UpdateService.count
            running: root.visible
        }

        TextLabel {
            visible: UpdateService.count > 0
            text: Math.round(countShown.value)
            mono: true
        }
    }

    // Takes the click, which would otherwise pin the panel.
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: UpdateService.openTerminal()
    }
}
