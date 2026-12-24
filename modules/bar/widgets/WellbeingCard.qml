pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.usage
import "../../../services/usage/usageLogic.js" as Usage

// Panel of the digital wellbeing widget (P5-020; redesigned at the user's
// request 2026-12-20, "something more visual"): the session's length as a
// heading, then the session as a large ring (WellbeingChart) split into the two applications used most, the
// other applications, the break (screen locked) and the time without
// activity, with the share in use in its middle, and its legend
// (WellbeingLegend) with each part's percentage and time. Below, today's
// time in use and a way to Settings → Statistics.
//
// `periods` (the general dashboard's subpanel, P5-033): without the title,
// which the subpanel has, and with a choice of this session, 7 days or 30
// days. Only the session has a length, so the days show their time in use as
// the heading and in the ring, and no part without activity.
Column {
    id: root

    property bool periods: false
    property string period: "session"
    readonly property bool wholeSession: root.period === "session"
    readonly property int usedSeconds: UsageService.revision >= 0 ? UsageService.sum("time", root.period) : 0

    // Now, every minute while shown, for the session's length.
    property real now: Date.now()
    readonly property real sessionSeconds: UsageService.sessionStart > 0 ? Math.max(0, (root.now - UsageService.sessionStart) / 1000) : 0
    // Not "parts": PanelHost reads that name as the panel's stepped shape.
    readonly property var sessionParts: UsageService.revision >= 0
        ? Usage.sessionShares(UsageService.top("time", root.period, 300), UsageService.sum("rest", root.period), root.wholeSession ? root.sessionSeconds : 0, 2) : []
    // The part lit in the ring and the legend: the one under the pointer in either.
    readonly property int litPart: chart.hoveredIndex >= 0 ? chart.hoveredIndex : legend.hoveredIndex
    readonly property int todaySeconds: UsageService.revision >= 0 ? UsageService.sum("time", "today") : 0

    width: Math.round(ThemeService.textSize * 22)
    spacing: ThemeService.spacing

    Timer {
        interval: 60000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    TextLabel {
        visible: !root.periods
        size: "lg"
        text: TranslationService.tr("wellbeing.title")
    }

    SegmentedChoice {
        visible: root.periods
        width: Math.min(implicitWidth, parent.width)
        label: TranslationService.tr("settings.usage.period")
        options: ["session", "7", "30"].map(p => ({ value: p, text: TranslationService.tr(`settings.usage.period.${p}`) }))
        selected: root.period
        onChosen: value => root.period = value
    }

    TextLabel {
        visible: !UsageService.enabled
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("wellbeing.off")
    }

    // The session's length, large, or the time in use of the days.
    TextLabel {
        visible: !root.wholeSession || root.sessionSeconds > 0
        width: parent.width
        size: "xl"
        font.weight: Font.DemiBold
        text: root.wholeSession ? TranslationService.tr("wellbeing.sessionHeading", { length: UsageService.durationText(root.sessionSeconds, false) })
            : TranslationService.tr("settings.usage.usedLine", { used: UsageService.durationText(root.usedSeconds, false) })
    }

    WellbeingChart {
        id: chart

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.round(ThemeService.textSize * 12)
        height: width
        // Whole hours from 100: the compact text stops at 99.
        centerText: root.wholeSession ? "" : root.usedSeconds >= 360000 ? TranslationService.tr("usage.compact.hours", { n: Math.floor(root.usedSeconds / 3600) })
            : UsageService.compactText(root.usedSeconds)
        label: root.wholeSession ? chart.sessionLabel
            : `${TranslationService.tr(`settings.usage.period.${root.period}`)}: ${TranslationService.tr("settings.usage.usedLine", { used: UsageService.durationText(root.usedSeconds, false) })}`
        parts: root.sessionParts
        highlighted: root.litPart
    }

    TextLabel {
        visible: root.sessionParts.length === 0
        anchors.horizontalCenter: parent.horizontalCenter
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.usage.none")
    }

    WellbeingLegend {
        id: legend

        width: parent.width
        parts: root.sessionParts
        highlighted: root.litPart
    }

    TextLabel {
        width: parent.width
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("wellbeing.todayUsed", { used: UsageService.durationText(root.todaySeconds, false) })
    }

    ActionButton {
        text: TranslationService.tr("wellbeing.more")
        onClicked: {
            PanelService.close("");
            SettingsService.openSection("usage", "");
        }
    }
}
