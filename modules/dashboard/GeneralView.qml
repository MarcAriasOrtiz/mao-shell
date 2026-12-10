pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config
import qs.services.hyprland
import qs.services.panels
import qs.services.theme
import "dashboardLogic.js" as Logic

// The General Dashboard's main view (COMPONENT_SPECS.md §21.4, P5-024): a grid
// of tiles from `dashboard.tiles` (dashboardLogic.normalizeTiles), packed in
// as many columns as its width allows (dashboardLogic.pack) and scrolled when
// they do not fit. Each tile is small (1×1 cells), wide (2×1) or large (2×2)
// and draws itself for its size; a click on one opens its detail as a
// subpanel. Tiles whose integration is missing (workspaces without Hyprland)
// are left out.
Flickable {
    id: root

    readonly property string screen: PanelService.activeScreen
    readonly property real gap: ThemeService.spacingMd
    readonly property int columns: Logic.columnsFor(root.width, Math.round(ThemeService.textSize * 10), root.gap)
    readonly property real cellWidth: (root.width - (root.columns - 1) * root.gap) / root.columns
    readonly property real rowHeight: Math.round(ThemeService.textSize * 9)
    readonly property var tiles: Logic.normalizeTiles(ConfigService.values.dashboard?.tiles)
        .filter(t => t.type !== "workspaces" || HyprlandService.available)
    readonly property var packed: Logic.pack(root.tiles, root.columns)

    contentWidth: root.width
    contentHeight: Math.max(0, root.packed.rows * (root.rowHeight + root.gap) - root.gap)
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    readonly property var components: ({
        clock: clockTile,
        weather: weatherTile,
        calendar: calendarTile,
        performance: performanceTile,
        network: networkTile,
        devices: devicesTile,
        actions: actionsTile,
        files: filesTile,
        workspaces: workspacesTile
    })

    Repeater {
        model: root.packed.tiles

        delegate: Loader {
            id: tile

            required property var modelData

            x: tile.modelData.col * (root.cellWidth + root.gap)
            y: tile.modelData.row * (root.rowHeight + root.gap)
            width: tile.modelData.w * root.cellWidth + (tile.modelData.w - 1) * root.gap
            height: tile.modelData.h * root.rowHeight + (tile.modelData.h - 1) * root.gap
            sourceComponent: root.components[tile.modelData.type] ?? null

            Binding {
                target: tile.item as DashboardBlock
                property: "size"
                value: tile.modelData.size
                when: tile.item !== null
            }

            Binding {
                target: tile.item as DashboardBlock
                property: "screen"
                value: root.screen
                when: tile.item !== null
            }
        }
    }

    Component {
        id: clockTile

        ClockTile {}
    }

    Component {
        id: weatherTile

        WeatherTile {}
    }

    Component {
        id: calendarTile

        CalendarTile {}
    }

    Component {
        id: performanceTile

        PerformanceTile {}
    }

    Component {
        id: networkTile

        NetworkTile {}
    }

    Component {
        id: devicesTile

        DevicesTile {}
    }

    Component {
        id: actionsTile

        ActionsTile {}
    }

    Component {
        id: filesTile

        FilesTile {}
    }

    Component {
        id: workspacesTile

        WorkspacesTile {}
    }
}
