pragma ComponentBehavior: Bound

import QtQuick
import qs.components.indicators
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.system
import qs.services.theme
import "../bar/widgets/performanceLogic.js" as Performance

// Dashboard tile (P5-024): CPU, memory and GPU use (metrics are sampled only
// while it is shown); large adds the temperatures. A click opens the
// performance dashboard as a subpanel.
DashboardBlock {
    id: root

    readonly property var metrics: Performance.indicators({ cpu: true, memory: true, gpu: true },
        SystemMetricsService.cpuUsage, SystemMetricsService.memory, SystemMetricsService.gpus)
    // Option `view`: bars with the numbers, or the numbers alone (always
    // alone one cell wide).
    readonly property bool numbersOnly: root.narrow || root.options.view === "numbers"
    // Two cells high: larger text and bars.
    readonly property bool roomy: root.cells.height >= 2
    readonly property var temperatures: SystemMetricsService.temperatures.filter(t => typeof t.celsius === "number").slice(0, 3)

    icon: "cpu"
    title: TranslationService.tr("dashboard.performance")
    onClicked: PanelService.openSubpanel("performance")

    MetricsConsumer {
        active: root.visible
    }

    // Centred in the tile; larger with room for it.
    Column {
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.roomy ? ThemeService.spacingMd : ThemeService.spacingSm

        Repeater {
            model: root.metrics

            Row {
                id: metric

                required property var modelData
                readonly property real labelWidth: Math.round(ThemeService.textSize * (root.size === "small" ? 4 : root.roomy ? 6 : 5))
                readonly property real valueWidth: Math.round(ThemeService.textSize * (root.roomy ? 3.6 : 3))

                width: parent.width
                spacing: ThemeService.spacingSm

                TextLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    width: metric.labelWidth
                    elide: Text.ElideRight
                    size: root.roomy ? "normal" : "sm"
                    text: TranslationService.tr(`performance.${metric.modelData.name}`)
                }

                Meter {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.numbersOnly
                    width: parent.width - metric.labelWidth - metric.valueWidth - 2 * ThemeService.spacingSm
                    height: root.roomy ? 12 : 8
                    value: metric.modelData.percent / 100
                }

                TextLabel {
                    width: root.numbersOnly ? parent.width - metric.labelWidth - ThemeService.spacingSm : metric.valueWidth
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    size: root.roomy && root.numbersOnly ? "lg" : root.roomy || (root.numbersOnly && !root.narrow) ? "normal" : "sm"
                    mono: true
                    text: `${metric.modelData.percent} %`
                }
            }
        }

        Item {
            visible: root.size === "large" && root.temperatures.length > 0
            width: 1
            height: ThemeService.spacingSm
        }

        Repeater {
            model: root.size === "large" ? root.temperatures : []

            Row {
                id: temperature

                required property var modelData

                width: parent.width

                TextLabel {
                    width: parent.width - celsius.width
                    elide: Text.ElideRight
                    size: "sm"
                    tone: "muted"
                    text: temperature.modelData.label
                }

                TextLabel {
                    id: celsius

                    size: "sm"
                    mono: true
                    text: `${Math.round(temperature.modelData.celsius)} °C`
                }
            }
        }
    }
}
