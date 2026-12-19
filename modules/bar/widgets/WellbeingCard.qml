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
// request 2026-12-20, "something more visual"): the current session as a
// large ring (WellbeingChart) split into the two applications used most, the
// other applications, the break (screen locked) and the time without
// activity, with the share in use in its middle, and its legend
// (WellbeingLegend) with each part's percentage and time. Below, today's
// time in use and a way to Settings → Statistics.
Column {
    id: root

    // Now, every minute while shown, for the session's length.
    property real now: Date.now()
    readonly property real sessionSeconds: UsageService.sessionStart > 0 ? Math.max(0, (root.now - UsageService.sessionStart) / 1000) : 0
    readonly property var parts: UsageService.revision >= 0
        ? Usage.sessionShares(UsageService.top("time", "session", 300), UsageService.sum("rest", "session"), root.sessionSeconds, 2) : []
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

    WellbeingChart {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.round(ThemeService.textSize * 12)
        height: width
        parts: root.parts
        sessionSeconds: root.sessionSeconds
    }

    WellbeingLegend {
        width: parent.width
        parts: root.parts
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
