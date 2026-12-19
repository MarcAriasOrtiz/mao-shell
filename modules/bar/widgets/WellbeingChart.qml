pragma ComponentBehavior: Bound

import QtQuick
import qs.components.indicators
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.usage
import "../../../services/usage/usageLogic.js" as Usage

// The digital wellbeing chart (P5-020): the session's parts
// (usageLogic.sessionShares) as a ring, with the share in use in its middle
// and, unless `compact`, "in use" and the session's length under it. Shared
// by the wellbeing panel and the dashboard tile; WellbeingLegend names the
// parts.
Donut {
    id: root

    property var parts: []
    property real sessionSeconds: 0
    property bool compact: false
    readonly property real inUseShare: root.parts.filter(p => p.kind === "app" || p.kind === "others").reduce((n, p) => n + p.share, 0)
    readonly property string percentText: `${Math.round(root.inUseShare * 100)} %`

    label: TranslationService.tr("wellbeing.chart", { percent: root.percentText })
    segments: root.parts.map((p, i) => ({ share: p.share, color: ThemeService[Usage.partColor(p, i)] }))

    Column {
        spacing: 0

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            size: root.compact ? "lg" : "display"
            mono: true
            font.weight: Font.DemiBold
            text: root.percentText
        }

        TextLabel {
            visible: !root.compact
            anchors.horizontalCenter: parent.horizontalCenter
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("wellbeing.inUse")
        }

        TextLabel {
            visible: !root.compact && root.sessionSeconds > 0
            anchors.horizontalCenter: parent.horizontalCenter
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("wellbeing.ofSession", { length: UsageService.durationText(root.sessionSeconds, true) })
        }
    }
}
