pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config
import qs.services.theme

// Dashboard tile (P5-028): high contrast, reduced motion and animations, as
// in Settings (accessibility.*). 1×1: the one chosen with the gear; 2×1:
// the three as icons; 2×2: the three with their names.
DashboardBlock {
    id: root

    readonly property var toggles: [
        { path: "accessibility.highContrast", icon: "visibility" },
        { path: "accessibility.reducedMotion", icon: "pause" },
        { path: "accessibility.animations", icon: "sparkles" }
    ]
    readonly property var shown: root.size === "small"
        ? root.toggles.filter(t => t.path === `accessibility.${root.options.toggle ?? "highContrast"}`) : root.toggles

    clickable: false
    showHeader: root.size !== "small"
    icon: "visibility"
    title: TranslationService.tr("dashboard.tile.accessibility")

    Row {
        id: row

        readonly property real cell: Math.floor((parent.width - (root.shown.length - 1) * row.spacing) / root.shown.length)

        width: parent.width
        height: root.areaHeight
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.shown

            TileButton {
                id: button

                required property var modelData
                readonly property bool value: ConfigService.values ? SettingsService.value(button.modelData.path) === true : false

                width: row.cell
                height: row.height
                compact: root.size === "wide"
                icon: button.modelData.icon
                iconSize: root.size === "wide" ? "md" : "lg"
                on: button.value
                text: TranslationService.tr(`settings.field.${button.modelData.path}.label`)
                onClicked: SettingsService.apply(button.modelData.path, !button.value)
            }
        }
    }
}
