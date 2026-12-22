pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.usage
import "../bar/widgets" as Bar
import "../../services/usage/usageLogic.js" as Usage

// Dashboard tile (P5-020): digital wellbeing, like the bar widget's panel.
// The session's length as a heading (user request 2026-12-20: it did not fit
// in the ring), then the session as a ring with the share in use in its
// middle and its legend (each application, the break, no activity). 1×1:
// its title and only the ring, filling the rest of the tile, with the session's length in at most
// two digits in its middle ("30m", "1,5h"; user request 2026-12-22); 2×1: the ring, as high as the tile, beside the
// heading and the parts that fit; 4×1: the same with the parts in two
// columns and each part's time; 2×2: the large ring over the legend.
// A click opens Settings → Statistics.
DashboardBlock {
    id: root

    property real now: Date.now()
    readonly property real sessionSeconds: UsageService.sessionStart > 0 ? Math.max(0, (root.now - UsageService.sessionStart) / 1000) : 0
    readonly property var parts: UsageService.revision >= 0
        ? Usage.sessionShares(UsageService.top("time", "session", 300), UsageService.sum("rest", "session"), root.sessionSeconds, 2) : []
    // The part lit in the ring and the legend: the one under the pointer in either.
    readonly property int litPart: chart.hoveredIndex >= 0 ? chart.hoveredIndex : legend.hoveredIndex
    readonly property bool tall: root.cells.height >= 2
    readonly property bool single: root.cells.width < 2
    // One row high and wide: the ring takes the whole height on the left,
    // the heading and the legend go beside it.
    readonly property bool side: !root.tall && !root.single
    readonly property real legendRow: Math.round(ThemeService.textSize * (root.tall ? 1.5 : 1.3))
    readonly property real bodyY: root.side || root.single ? 0 : heading.height + ThemeService.spacingSm
    readonly property real bodyHeight: Math.max(0, root.areaHeight - root.bodyY)
    // Two rows high: the ring takes what the whole legend leaves.
    readonly property real legendHeight: root.parts.length * root.legendRow + Math.max(0, root.parts.length - 1) * Math.round(ThemeService.spacingSm / 2)
    readonly property real chartSize: root.single ? Math.min(root.areaWidth, root.bodyHeight)
        : root.tall ? Math.max(0, Math.min(root.areaWidth, root.bodyHeight - root.legendHeight - ThemeService.spacingSm)) : root.areaHeight
    readonly property real besideX: root.side ? root.chartSize + ThemeService.spacingLg : 0

    icon: "wellbeing"
    title: TranslationService.tr("dashboard.tile.wellbeing")
    onClicked: {
        SettingsService.openSection("usage", "");
        PanelService.close("dashboard");
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    TextLabel {
        id: heading

        visible: !root.single
        x: root.besideX
        width: parent.width - x
        size: root.single ? "normal" : root.tall ? "xl" : "lg"
        font.weight: Font.DemiBold
        text: root.sessionSeconds <= 0 || root.single ? ""
            : TranslationService.tr("wellbeing.sessionHeading", { length: UsageService.durationText(root.sessionSeconds, false) })
    }

    Bar.WellbeingChart {
        id: chart

        x: root.tall || root.single ? Math.round((parent.width - width) / 2) : 0
        y: root.bodyY
        width: root.chartSize
        height: root.chartSize
        compact: !root.tall
        centerText: root.single && root.sessionSeconds > 0 ? UsageService.compactText(root.sessionSeconds) : ""
        parts: root.parts
        highlighted: root.litPart
    }

    Bar.WellbeingLegend {
        id: legend

        visible: !root.single
        x: root.besideX
        y: root.side ? heading.height + ThemeService.spacingSm : chart.y + chart.height + ThemeService.spacingSm
        width: parent.width - x
        // Two columns on a wide tile one row high.
        columns: root.side && root.cells.width >= 4 ? 2 : 1
        compact: root.cells.width < 4
        rowHeight: root.legendRow
        highlighted: root.litPart
        // As many as fit (the parts keep their order: applications first).
        parts: root.parts.slice(0, root.side ? columns * Math.max(1, Math.floor((root.areaHeight - y + rowSpacing) / (root.legendRow + rowSpacing))) : root.parts.length)
    }
}
