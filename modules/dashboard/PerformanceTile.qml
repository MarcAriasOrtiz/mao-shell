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
// while it is shown) as bars, numbers or rings (option `view`). With room
// (two cells high, or four wide) and the option `history` on, a graph of the
// last two minutes of the three, in their colours; with it off, two cells
// high adds the temperatures. A click opens the performance dashboard as a
// subpanel.
DashboardBlock {
    id: root

    readonly property var metrics: Performance.indicators({ cpu: true, memory: true, gpu: true },
        SystemMetricsService.cpuUsage, SystemMetricsService.memory, SystemMetricsService.gpus)
    readonly property string view: root.options.view ?? "bars"
    // Numbers alone one cell wide (unless rings).
    readonly property bool numbersOnly: root.view === "numbers" || (root.narrow && root.view !== "rings")
    // Two cells high: larger text and bars.
    readonly property bool roomy: root.cells.height >= 2
    readonly property bool showsHistory: root.options.history !== "off" && (root.roomy || root.cells.width >= 4)
    // The graph beside the values (one row, four wide) or below them.
    readonly property bool historyBeside: root.showsHistory && !root.roomy
    readonly property var temperatures: SystemMetricsService.temperatures.filter(t => typeof t.celsius === "number").slice(0, 3)
    // Each metric's colour, the same in the rings and the graph.
    readonly property var colors: ({ cpu: ThemeService.accent, memory: ThemeService.primary, gpu: ThemeService.info })
    // The graph's top: a little over the highest value shown, in tens, from
    // 20 to 100, the same for the three lines so they compare.
    readonly property real ceiling: {
        const h = SystemMetricsService.history;
        const all = (h.cpu ?? []).concat(h.memory ?? [], h.gpu ?? []);
        const top = all.length > 0 ? Math.max.apply(null, all) : 0;
        return Math.min(100, Math.max(20, Math.ceil(top * 1.25 / 10) * 10));
    }

    icon: "cpu"
    title: TranslationService.tr("dashboard.performance")
    onClicked: PanelService.openSubpanel("performance")

    MetricsConsumer {
        active: root.visible
    }

    // The values: left of the graph, above it, or alone and centred.
    Item {
        id: valuesArea

        width: root.historyBeside ? Math.round(parent.width * 0.42) : parent.width
        height: root.showsHistory && !root.historyBeside ? Math.round(parent.height * (root.view === "rings" ? 0.5 : 0.42)) : parent.height

        // Bars or numbers ---------------------------------------------------
        Column {
            visible: root.view !== "rings"
            width: parent.width
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.roomy && !root.showsHistory ? ThemeService.spacingMd : ThemeService.spacingSm

            Repeater {
                model: root.metrics

                Row {
                    id: metric

                    required property var modelData
                    readonly property bool large: root.roomy && !root.showsHistory
                    readonly property real labelWidth: Math.round(ThemeService.textSize * (root.size === "small" ? 4 : metric.large ? 6 : 5))
                    readonly property real valueWidth: Math.round(ThemeService.textSize * (metric.large ? 3.6 : 3))

                    width: parent.width
                    spacing: ThemeService.spacingSm

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        width: metric.labelWidth
                        elide: Text.ElideRight
                        size: metric.large ? "normal" : "sm"
                        color: root.showsHistory ? root.colors[metric.modelData.name] : ThemeService.text
                        text: TranslationService.tr(`performance.${metric.modelData.name}`)
                    }

                    Meter {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !root.numbersOnly
                        width: parent.width - metric.labelWidth - metric.valueWidth - 2 * ThemeService.spacingSm
                        height: Math.round((metric.large ? 12 : 8) * ThemeService.uiScale)
                        value: metric.modelData.percent / 100
                    }

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.numbersOnly ? parent.width - metric.labelWidth - ThemeService.spacingSm : metric.valueWidth
                        horizontalAlignment: Text.AlignRight
                        size: metric.large && root.numbersOnly ? "lg" : metric.large || (root.numbersOnly && !root.narrow) ? "normal" : "sm"
                        mono: true
                        text: `${metric.modelData.percent} %`
                    }
                }
            }
        }

        // Rings -------------------------------------------------------------
        Row {
            id: rings

            readonly property int count: Math.max(1, root.metrics.length)
            readonly property bool named: valuesArea.height >= ThemeService.textSize * 5
            readonly property real side: Math.max(0, Math.min(valuesArea.height - (rings.named ? ThemeService.textSize * 1.4 + 4 : 0),
                (valuesArea.width - spacing * (rings.count - 1)) / rings.count, ThemeService.textSize * 6))

            visible: root.view === "rings"
            anchors.centerIn: parent
            spacing: ThemeService.spacingMd

            Repeater {
                model: root.metrics

                Column {
                    id: ringItem

                    required property var modelData

                    spacing: 4

                    Ring {
                        width: rings.side
                        height: rings.side
                        value: ringItem.modelData.percent / 100
                        color: root.colors[ringItem.modelData.name]
                        label: TranslationService.tr(`performance.${ringItem.modelData.name}`)

                        TextLabel {
                            mono: true
                            font.pixelSize: Math.max(9, Math.round(rings.side * 0.24))
                            text: `${ringItem.modelData.percent}`
                        }
                    }

                    TextLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: rings.named
                        size: "sm"
                        tone: "muted"
                        text: TranslationService.tr(`performance.${ringItem.modelData.name}`)
                    }
                }
            }
        }
    }

    // History -----------------------------------------------------------------
    Item {
        id: graph

        visible: root.showsHistory
        x: root.historyBeside ? valuesArea.width + ThemeService.spacingLg : 0
        y: root.historyBeside ? 0 : valuesArea.height + ThemeService.spacingMd
        width: parent.width - x
        height: parent.height - y

        Rectangle {
            anchors.fill: parent
            radius: ThemeService.radius
            color: Qt.alpha(ThemeService.surfaceHovered, 0.35)
        }

        Repeater {
            model: root.metrics

            Sparkline {
                required property var modelData

                anchors.fill: parent
                anchors.margins: 4
                length: 60
                ceiling: root.ceiling
                filled: modelData.name === "cpu"
                color: root.colors[modelData.name]
                values: SystemMetricsService.history[modelData.name] ?? []
            }
        }
    }

    // Two cells high without the graph: the temperatures below the values.
    Column {
        visible: root.roomy && !root.showsHistory && root.temperatures.length > 0
        anchors.bottom: parent.bottom
        width: parent.width

        Repeater {
            model: root.roomy && !root.showsHistory ? root.temperatures : []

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
