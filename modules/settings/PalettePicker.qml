pragma ComponentBehavior: Bound

import QtQuick
import qs.services.theme
import "../bar/widgets"

// The palette chooser of the settings window (P5-014, settings field kind
// "palettes"): the Wallust variants of the current wallpaper as cards
// (PaletteCards), previewed when pointed at, chosen with a click.
Item {
    id: root

    implicitHeight: cards.implicitHeight
    height: implicitHeight

    PaletteCards {
        id: cards

        width: root.width
        columns: Math.max(2, Math.min(6, Math.floor(root.width / (ThemeService.textSize * 10))))
    }
}
