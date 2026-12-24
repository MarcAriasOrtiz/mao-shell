pragma ComponentBehavior: Bound

import QtQuick
import qs.components.motion
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.system
import qs.services.theme
import "performanceLogic.js" as Logic

// CPU, RAM and GPU use in the bar (COMPONENT_SPECS.md §10.1). It consumes the
// metrics only while it is visible; a metric without a value takes no space.
// Hovering opens the performance dashboard (information only).
//
// Settings: cpu, memory, gpu - whether each one is shown (default true).
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        PerformanceDashboard {}
    }

    readonly property var indicators: Logic.indicators({
        cpu: root.settings?.cpu ?? true,
        memory: root.settings?.memory ?? true,
        gpu: root.settings?.gpu ?? true
    }, SystemMetricsService.cpuUsage, SystemMetricsService.memory, SystemMetricsService.gpus)

    // A minimum size, so the widget is visible and reads before it has values.
    width: Math.max(1, grid.implicitWidth)
    height: Math.max(1, grid.implicitHeight)

    Accessible.role: Accessible.Indicator
    Accessible.name: root.indicators.map(i => `${TranslationService.tr(`performance.${i.name}`)} ${i.percent} %`).join(", ")

    MetricsConsumer {
        active: root.visible
    }

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingMd
        horizontalItemAlignment: Grid.AlignHCenter

        Repeater {
            // The names only, so a new value does not rebuild the indicators.
            model: root.indicators.length

            delegate: Grid {
                id: indicator

                required property int index
                readonly property var entry: root.indicators[index] ?? null

                rows: root.vertical ? -1 : 1
                columns: root.vertical ? 1 : -1
                spacing: ThemeService.spacingSm
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter

                Icon {
                    name: indicator.entry?.icon ?? ""
                    size: "md"
                    tone: "bar"
                }

                SmoothNumber {
                    id: shown

                    target: indicator.entry?.percent ?? 0
                    running: root.visible
                }

                TextLabel {
                    // The width of the longest value, so the bar does not move.
                    width: widest.advanceWidth
                    horizontalAlignment: root.vertical ? Text.AlignHCenter : Text.AlignLeft
                    mono: true
                    text: `${Math.round(shown.value)}${root.vertical ? "" : "%"}`
                }
            }
        }
    }

    TextMetrics {
        id: widest

        font.family: ThemeService.fontMono
        font.pixelSize: ThemeService.textSize
        text: root.vertical ? "100" : "100%"
    }
}
