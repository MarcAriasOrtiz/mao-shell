pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.usage
import "../bar/widgets" as Bar
import "../../services/usage/usageLogic.js" as Usage

// Dashboard tile (P5-020): digital wellbeing, the same chart as the bar
// widget's panel (the session as a ring with the share in use, and its
// legend). 1×1: the ring alone; 2×1: the ring beside the three first parts;
// 4×1: the ring beside every part with its time; 2×2: the large ring over
// the legend. A click opens Settings → Statistics.
DashboardBlock {
    id: root

    property real now: Date.now()
    readonly property real sessionSeconds: UsageService.sessionStart > 0 ? Math.max(0, (root.now - UsageService.sessionStart) / 1000) : 0
    readonly property var parts: UsageService.revision >= 0
        ? Usage.sessionShares(UsageService.top("time", "session", 300), UsageService.sum("rest", "session"), root.sessionSeconds, 2) : []
    readonly property bool tall: root.cells.height >= 2
    readonly property bool single: root.cells.width < 2
    readonly property real chartSize: root.single ? Math.min(root.areaWidth, root.areaHeight)
        : root.tall ? Math.min(root.areaWidth, root.areaHeight * 0.55) : root.areaHeight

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

    Bar.WellbeingChart {
        id: chart

        x: root.tall || root.single ? Math.round((parent.width - width) / 2) : 0
        width: root.chartSize
        height: root.chartSize
        compact: !root.tall
        parts: root.parts
        sessionSeconds: root.sessionSeconds
    }

    Bar.WellbeingLegend {
        visible: !root.single
        x: root.tall ? 0 : chart.width + ThemeService.spacingMd
        y: root.tall ? chart.height + ThemeService.spacingSm : Math.max(0, Math.round((root.areaHeight - height) / 2))
        width: root.tall ? parent.width : parent.width - x
        compact: root.cells.width < 4
        rowHeight: Math.round(ThemeService.textSize * (root.tall ? 1.5 : 1.35))
        parts: root.tall || root.cells.width >= 4 ? root.parts : root.parts.slice(0, 3)
    }
}
