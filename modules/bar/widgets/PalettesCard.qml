pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.theme

// Panel of the palettes widget (P5-014): the Wallust variants of the current
// wallpaper (PaletteCards), previewed when pointed at, chosen with a click.
Column {
    id: root

    width: Math.round(ThemeService.textSize * 24)
    spacing: ThemeService.spacing

    TextLabel {
        size: "lg"
        text: TranslationService.tr("palettes.title")
    }

    PaletteCards {
        width: parent.width
        columns: 2
    }
}
