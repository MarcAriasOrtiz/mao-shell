pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import "../dashboard"
import qs.services.applications
import qs.services.config
import qs.services.theme

// Dashboard tile (P5-026, COMPONENT_SPECS §21.8): the installed settings
// applications as icons; the one under the pointer or focused is named in
// the header. A click (or Enter, Space) launches it and closes the panel.
DashboardBlock {
    id: root

    property string hoveredName: ""

    clickable: false
    icon: "apps"
    title: TranslationService.tr("control.settingsApps")
    subtitle: root.hoveredName
    subtitleRoom: true

    TextLabel {
        visible: ApplicationService.settingsApps.length === 0
        width: root.areaWidth
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("control.noSettingsApps")
    }

    // Square buttons as large as the tile allows (up to a limit), in the
    // number of columns that makes them largest, centred.
    Grid {
        id: grid

        readonly property int count: ApplicationService.settingsApps.length
        // { cell, columns }: the largest square for the count, within limits.
        readonly property var fit: {
            let best = { cell: 0, columns: 1 };
            for (let c = 1; c <= Math.max(1, grid.count); c++) {
                const rows = Math.ceil(grid.count / c);
                const size = Math.min((root.areaWidth - (c - 1) * spacing) / c, (root.areaHeight - (rows - 1) * spacing) / rows);
                if (size > best.cell)
                    best = { cell: size, columns: c };
            }
            return { cell: Math.max(ThemeService.textSize * 2, Math.min(best.cell, ThemeService.textSize * 5.5)), columns: best.columns };
        }
        readonly property real cell: grid.fit.cell

        anchors.centerIn: parent
        columns: grid.fit.columns
        spacing: ThemeService.spacingSm

        Repeater {
            model: ApplicationService.settingsApps

            SettingsApp {
                required property var modelData

                width: grid.cell
                height: grid.cell
                iconSize: grid.cell * 0.62
                app: modelData
                compact: true
                onHoveredChanged: {
                    if (hovered)
                        root.hoveredName = modelData.name ?? "";
                    else if (root.hoveredName === (modelData.name ?? ""))
                        root.hoveredName = "";
                }
            }
        }
    }
}
