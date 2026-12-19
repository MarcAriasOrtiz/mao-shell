pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme
import qs.services.usage

// Panel of the digital wellbeing widget (P5-020): today's time in use, how
// long ago the session started, today's break time (screen locked), the applications used most today and a way
// to Settings → Statistics.
Column {
    id: root

    // Now, every minute while shown, for the session's length.
    property real now: Date.now()
    readonly property int todaySeconds: UsageService.revision >= 0 ? UsageService.sum("time", "today") : 0
    readonly property var rows: UsageService.revision >= 0 ? UsageService.top("time", "today", 5) : []
    readonly property int restSeconds: UsageService.revision >= 0 ? UsageService.sum("rest", "today") : 0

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
        size: "xl"
        mono: true
        font.weight: Font.DemiBold
        text: UsageService.durationText(root.todaySeconds, false)

        Accessible.name: TranslationService.tr("wellbeing.todayUsed", { used: text })
    }

    TextLabel {
        visible: UsageService.sessionStart > 0
        width: parent.width
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("wellbeing.session", { length: UsageService.durationText((root.now - UsageService.sessionStart) / 1000, false) })
    }

    TextLabel {
        width: parent.width
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("usage.restLine", { rest: UsageService.durationText(root.restSeconds, false) })
    }

    TextLabel {
        visible: !UsageService.enabled || root.rows.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr(UsageService.enabled ? "wellbeing.none" : "wellbeing.off")
    }

    UsageBars {
        width: parent.width
        rows: root.rows
    }

    ActionButton {
        text: TranslationService.tr("wellbeing.more")
        onClicked: {
            PanelService.close("");
            SettingsService.openSection("usage", "");
        }
    }
}
