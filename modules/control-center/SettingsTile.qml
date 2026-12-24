pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import "../dashboard"
import qs.services.config
import qs.services.panels
import qs.services.theme
import "controlLogic.js" as Logic

// Dashboard tile (P5-026): mao-shell's settings sections opened most
// (controlLogic.SETTINGS_SHORTCUTS), a button each, and "All settings",
// which opens Settings where it was left. Each opens Settings at its
// section and closes the panel. The buttons lose their names when the tile
// is too small for them.
DashboardBlock {
    id: root

    readonly property var shortcuts: Logic.SETTINGS_SHORTCUTS.concat([{ section: "", icon: "settings" }])

    function open(section: string) {
        SettingsService.openSection(section, "");
        PanelService.close("dashboard");
    }

    clickable: false
    icon: "settings"
    title: TranslationService.tr("control.maoSettings")

    Grid {
        id: grid

        readonly property real minimum: Math.round(ThemeService.textSize * 5.5)
        readonly property real named: Math.round(ThemeService.textSize * 4)
        readonly property int count: root.shortcuts.length
        // As many per row as fit named; one row, or two when there is room.
        readonly property int perRow: Math.max(1, Math.min(grid.count, Math.floor((root.areaWidth + spacing) / (grid.minimum + spacing))))
        readonly property bool compact: Math.ceil(grid.count / grid.perRow) * (grid.named + spacing) - spacing > root.areaHeight

        readonly property int rowCount: Math.ceil(grid.count / grid.columns)
        // Named buttons share the tile's height, up to a limit.
        readonly property real buttonHeight: Math.min(Math.round(ThemeService.textSize * 6),
            Math.max(grid.named, (root.areaHeight - (grid.rowCount - 1) * spacing) / grid.rowCount))

        width: root.areaWidth
        anchors.verticalCenter: parent.verticalCenter
        columns: grid.compact ? grid.count : grid.perRow
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.shortcuts

            TileButton {
                required property var modelData

                width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
                height: grid.compact ? Math.min(root.areaHeight, width) : grid.buttonHeight
                compact: grid.compact
                icon: modelData.icon
                text: TranslationService.tr(modelData.section === "" ? "control.allSettings.short" : `settings.section.${modelData.section}`)
                onClicked: root.open(modelData.section)
            }
        }
    }
}
