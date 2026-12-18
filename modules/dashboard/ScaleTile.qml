pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.theme

// Dashboard tile (P5-028): the interface scale and the text size, as in
// Settings → Appearance → Size (accessibility.uiScale, textScale), among
// the same steps.
DashboardBlock {
    id: root

    readonly property var steps: [75, 100, 120, 140]
    readonly property var scales: ["accessibility.uiScale", "accessibility.textScale"]

    clickable: false
    icon: "visibility"
    title: TranslationService.tr("dashboard.tile.scale")

    Column {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.scales

            Column {
                id: scaleRow

                required property string modelData
                readonly property int value: ConfigService.values ? SettingsService.value(scaleRow.modelData) : 100

                width: parent.width
                spacing: 2

                TextLabel {
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr(`settings.field.${scaleRow.modelData}.label`)
                }

                TileChoice {
                    width: parent.width
                    height: Math.max(ThemeService.textSize * 2, Math.floor((root.areaHeight - 2 * ThemeService.textSize * 1.4 - 3 * ThemeService.spacingSm) / 2))
                    columns: 4
                    label: TranslationService.tr(`settings.field.${scaleRow.modelData}.label`)
                    selected: String(root.steps.reduce((a, b) => Math.abs(b - scaleRow.value) < Math.abs(a - scaleRow.value) ? b : a))
                    options: root.steps.map(s => ({ value: String(s), text: `${s} %` }))
                    onChosen: value => SettingsService.apply(scaleRow.modelData, Number(value))
                }
            }
        }
    }
}
