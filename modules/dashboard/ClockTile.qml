pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.text
import qs.services.config
import qs.services.theme

// Dashboard tile (P5-024): the time and the date. 1×1: time and a short date;
// 2×1: time, weekday and date; 1×2: hours over minutes, large, then the date;
// 2×2: a large time, weekday and date.
DashboardBlock {
    id: root

    clickable: false
    showHeader: false

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    readonly property string weekday: {
        const t = clock.date.toLocaleString(TranslationService.locale, "dddd");
        return t.charAt(0).toLocaleUpperCase() + t.slice(1);
    }

    Column {
        width: parent.width
        visible: root.size !== "tall"

        TextLabel {
            font.pixelSize: Math.round(ThemeService.textSizeXl * (root.size === "large" ? 3.4 : root.size === "wide" ? 1.9 : 1.5))
            font.bold: true
            mono: true
            text: clock.date.toLocaleString(TranslationService.locale, "HH:mm")
        }

        TextLabel {
            size: root.size === "large" ? "lg" : "normal"
            text: root.weekday
        }

        TextLabel {
            width: parent.width
            elide: Text.ElideRight
            tone: "muted"
            size: root.size === "large" ? "normal" : "sm"
            text: clock.date.toLocaleString(TranslationService.locale, root.size === "small" ? "d MMM" : TranslationService.dateFormat)
        }
    }

    // Tall: hours over minutes.
    Column {
        width: parent.width
        visible: root.size === "tall"

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Math.round(ThemeService.textSizeXl * 3)
            font.bold: true
            mono: true
            text: clock.date.toLocaleString(TranslationService.locale, "HH")
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Math.round(ThemeService.textSizeXl * 3)
            font.bold: true
            mono: true
            tone: "muted"
            text: clock.date.toLocaleString(TranslationService.locale, "mm")
        }

        Item {
            width: 1
            height: ThemeService.spacingMd
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.weekday
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            size: "sm"
            tone: "muted"
            text: clock.date.toLocaleString(TranslationService.locale, "d MMM")
        }
    }
}
