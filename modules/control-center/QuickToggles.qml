pragma ComponentBehavior: Bound

import QtQuick
import "../dashboard"
import qs.services.config
import qs.services.theme

// The Control Center's quick toggles (P5-026): Wi-Fi, Bluetooth, Do Not
// Disturb, keep awake, microphone mute and game mode, each a button filled
// while on (ControlToggles); a toggle whose service or hardware is missing
// stays dimmed. Six in a row when they fit, else three per row when two rows
// of named buttons fit in `room`, else six icons alone.
// Keyboard: Tab between them, Space or Enter toggles.
Grid {
    id: root

    // The height the toggles may take (a tile's room); they are centred in
    // it by their owner.
    property real room: Math.round(ThemeService.textSize * 5)
    readonly property real minimum: Math.round(ThemeService.textSize * 6.5)
    readonly property real named: Math.round(ThemeService.textSize * 5)
    readonly property bool wide: root.width >= root.minimum * 6 + root.spacing * 5
    readonly property bool compact: root.wide ? root.room < root.named
        : root.room < root.named * 2 + root.spacing
    readonly property real buttonHeight: root.compact ? Math.min(root.room, (root.width - root.spacing * 5) / 6)
        : Math.min(root.named, (root.room - root.spacing * (root.rows - 1)) / root.rows)

    ControlToggles {
        id: toggles
    }

    columns: root.wide || root.compact ? 6 : 3
    rows: Math.ceil(6 / root.columns)
    spacing: ThemeService.spacingSm

    Repeater {
        model: toggles.list

        TileButton {
            required property var modelData

            width: (root.width - root.spacing * (root.columns - 1)) / root.columns
            height: root.buttonHeight
            compact: root.compact
            enabled: modelData.available
            icon: modelData.icon
            on: modelData.on
            text: TranslationService.tr(modelData.key)
            onClicked: toggles.toggle(modelData.id)
        }
    }
}
