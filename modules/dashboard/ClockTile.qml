pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.text
import qs.services.config
import qs.services.theme

// Dashboard tile (P5-024): the time and the date, larger with the tile.
DashboardBlock {
    id: root


    clickable: false
    showHeader: false

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Column {
        width: parent.width

        TextLabel {
            font.pixelSize: Math.round(ThemeService.textSizeXl * (root.size === "large" ? 3.4 : root.size === "wide" ? 1.9 : 1.5))
            font.bold: true
            mono: true
            text: clock.date.toLocaleString(TranslationService.locale, "HH:mm")
        }

        TextLabel {
            size: root.size === "large" ? "lg" : "normal"
            text: {
                const t = clock.date.toLocaleString(TranslationService.locale, "dddd");
                return t.charAt(0).toLocaleUpperCase() + t.slice(1);
            }
        }

        TextLabel {
            width: parent.width
            elide: Text.ElideRight
            tone: "muted"
            size: root.size === "large" ? "normal" : "sm"
            text: clock.date.toLocaleString(TranslationService.locale, root.size === "small" ? "d MMM" : TranslationService.dateFormat)
        }
    }
}
