pragma ComponentBehavior: Bound

import QtQuick
import "../bar/widgets"
import qs.services.config
import qs.services.theme
import qs.services.wallpaper

// Dashboard tile (P5-014): the Wallust variants of the current wallpaper as
// cards (PaletteCards), previewed when pointed at, chosen with a click. 2×1:
// two rows of three, without names; 4×1: one row of six; 2×2: three rows of
// two, with names.
DashboardBlock {
    id: root

    clickable: false
    icon: "palette"
    title: TranslationService.tr("palettes.title")

    PaletteCards {
        readonly property int rows: root.cells.width >= 4 ? 1 : root.cells.height >= 2 ? 3 : 2

        width: parent.width
        columns: root.cells.width >= 4 ? 6 : root.cells.height >= 2 ? 2 : 3
        names: root.cells.height >= 2 || root.cells.width >= 4
        cardHeight: Math.max(ThemeService.textSize * 1.6, Math.floor((root.areaHeight - (rows - 1) * ThemeService.spacingSm) / rows) - (PaletteService.status === "ready" ? 0 : ThemeService.textSize * 1.5))
    }
}
