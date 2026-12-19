pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.usage
import "../bar/widgets" as Bar

// Dashboard tile (P5-020): digital wellbeing. Today's time in use, large;
// with room, the applications used most today (UsageBars), today's break
// time (screen locked; 2×2 and 4×1) and, at 2×2, how long ago the session
// started. 1×1: the time alone; 2×1: the time and two
// applications; 4×1: the time beside four; 2×2: five and the session.
// A click opens Settings → Statistics.
DashboardBlock {
    id: root

    property real now: Date.now()
    readonly property int todaySeconds: UsageService.revision >= 0 ? UsageService.sum("time", "today") : 0
    readonly property int rowCount: root.cells.width >= 4 ? 4 : root.cells.height >= 2 ? 5 : root.cells.width >= 2 ? 2 : 0
    readonly property var rows: UsageService.revision >= 0 && root.rowCount > 0 ? UsageService.top("time", "today", root.rowCount) : []
    readonly property bool wide: root.cells.width >= 4
    readonly property int restSeconds: UsageService.revision >= 0 ? UsageService.sum("rest", "today") : 0

    icon: "timer"
    title: TranslationService.tr("dashboard.tile.wellbeing")
    onClicked: {
        SettingsService.openSection("usage", "");
        PanelService.close("dashboard");
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.visible && root.cells.height >= 2
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    Column {
        id: summary

        width: root.wide ? Math.round(parent.width * 0.32) : parent.width
        spacing: Math.round(ThemeService.spacingSm / 2)

        TextLabel {
            width: parent.width
            size: root.rowCount === 0 || root.wide || root.cells.height >= 2 ? "xl" : "lg"
            mono: true
            font.weight: Font.DemiBold
            text: UsageService.durationText(root.todaySeconds, root.cells.width < 2)

            Accessible.name: TranslationService.tr("wellbeing.todayUsed", { used: text })
        }

        TextLabel {
            width: parent.width
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("wellbeing.today")
        }

        TextLabel {
            visible: root.cells.height >= 2 && UsageService.sessionStart > 0
            width: parent.width
            size: "sm"
            tone: "muted"
            wrapMode: Text.Wrap
            text: TranslationService.tr("wellbeing.session", { length: UsageService.durationText((root.now - UsageService.sessionStart) / 1000, false) })
        }

        TextLabel {
            visible: root.cells.height >= 2 || root.wide
            width: parent.width
            size: "sm"
            tone: "muted"
            wrapMode: Text.Wrap
            text: TranslationService.tr("usage.restLine", { rest: UsageService.durationText(root.restSeconds, false) })
        }
    }

    Bar.UsageBars {
        x: root.wide ? summary.width + ThemeService.spacingMd : 0
        y: root.wide ? 0 : summary.height + ThemeService.spacingSm
        width: root.wide ? parent.width - x : parent.width
        visible: root.rowCount > 0
        rows: root.rows
        rowHeight: Math.round(ThemeService.textSize * 1.6)
    }
}
