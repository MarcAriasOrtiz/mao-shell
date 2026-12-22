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
Column {
    id: root

    // Now, every minute while shown, for the session's length.
    property real now: Date.now()
    readonly property real sessionSeconds: UsageService.sessionStart > 0 ? Math.max(0, (root.now - UsageService.sessionStart) / 1000) : 0
    // Not "parts": PanelHost reads that name as the panel's stepped shape.
    readonly property var sessionParts: UsageService.revision >= 0
        ? Usage.sessionShares(UsageService.top("time", "session", 300), UsageService.sum("rest", "session"), root.sessionSeconds, 2) : []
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
        size: "lg"
        text: TranslationService.tr("wellbeing.title")
    }

    TextLabel {
        visible: !UsageService.enabled
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("wellbeing.off")
    }

    // The session's length, large.
    TextLabel {
        visible: root.sessionSeconds > 0
        width: parent.width
        size: "xl"
        font.weight: Font.DemiBold
        text: TranslationService.tr("wellbeing.sessionHeading", { length: UsageService.durationText(root.sessionSeconds, false) })
    }

    WellbeingChart {
        id: chart

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.round(ThemeService.textSize * 12)
        height: width
        parts: root.sessionParts
        highlighted: root.litPart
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
