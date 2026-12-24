pragma ComponentBehavior: Bound

import QtQuick
import qs.services.theme

// A row of TileButtons sharing a tile's content area (P5-024), centred, as
// large as the room allows; they lose their names when they get too small.
// model: [{ id, icon, text, on? }]; activated(id) on a click.
Item {
    id: root

    property var model: []

    signal activated(string id)

    readonly property int count: Math.max(1, root.model.length)
    readonly property real gap: ThemeService.spacingSm
    readonly property real buttonWidth: Math.min(Math.round(ThemeService.textSize * 7.5), (root.width - root.gap * (root.count - 1)) / root.count)
    readonly property real buttonHeight: Math.min(Math.round(ThemeService.textSize * 5), root.height)
    readonly property bool compact: root.buttonWidth < ThemeService.textSize * 4.5 || root.buttonHeight < ThemeService.textSize * 3.6

    Row {
        anchors.centerIn: parent
        spacing: root.gap

        Repeater {
            model: root.model

            TileButton {
                required property var modelData

                width: root.buttonWidth
                height: root.buttonHeight
                compact: root.compact
                icon: modelData.icon
                text: modelData.text
                on: modelData.on ?? false
                onClicked: root.activated(modelData.id)
            }
        }
    }
}
