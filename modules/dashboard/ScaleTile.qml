pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.theme

// Dashboard tile (P5-028): the interface scale and the text size, as in
// Settings → Appearance → Size (accessibility.uiScale, textScale), among
// the same steps. One row high the names go beside the steps, not over them.
DashboardBlock {
    id: root

    readonly property var steps: [75, 100, 120, 140]
    readonly property var scales: ["accessibility.uiScale", "accessibility.textScale"]

    readonly property bool low: root.cells.height < 2
    // The height of a row of steps.
    readonly property real choiceHeight: Math.max(ThemeService.textSize * 1.6, Math.floor(root.low ? (root.areaHeight - ThemeService.spacingSm) / 2
        : (root.areaHeight - 2 * ThemeService.textSize * 1.4 - 3 * ThemeService.spacingSm) / 2))

    clickable: false
    icon: "visibility"
    title: TranslationService.tr("dashboard.tile.scale")

    Column {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.scales

            Grid {
                id: scaleRow

                required property string modelData
                readonly property int value: ConfigService.values ? SettingsService.value(scaleRow.modelData) : 100

                width: parent.width
                columns: root.low ? 2 : 1
                rowSpacing: 2
                columnSpacing: ThemeService.spacing
                verticalItemAlignment: Grid.AlignVCenter

                TextLabel {
                    id: name

                    width: root.low ? Math.round(scaleRow.width * 0.28) : scaleRow.width
                    elide: Text.ElideRight
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr(`settings.field.${scaleRow.modelData}.label`)
                }

                TileChoice {
                    width: root.low ? scaleRow.width - name.width - scaleRow.columnSpacing : scaleRow.width
                    height: root.choiceHeight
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
