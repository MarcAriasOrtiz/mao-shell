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
// (sized to the ring) and, unless `compact` or small, "in use" under it. The
// session's length is the owner's heading (user request 2026-12-20: it did
// not fit in the ring). Shared by the wellbeing panel and the dashboard
// tile; WellbeingLegend names the parts. `centerText`, when set, takes the
// place of the share in use (the 1×1 tile shows the session's length there).
// While a part is lit (`highlighted`), the middle shows that part's share.
Donut {
    id: root

    property var parts: []

    // A part's colour (usageLogic.partColor): its theme colour over the surface.
    function colorOf(part, index) {
        const c = Usage.partColor(part, index), s = ThemeService.surface;
        return Qt.tint(ThemeService[c.role], Qt.rgba(s.r, s.g, s.b, 1 - c.strength));
    }
    property bool compact: false
    property string centerText: ""
    readonly property var litPart: root.parts[root.highlighted] ?? null
    readonly property real inUseShare: root.parts.filter(p => p.kind === "app" || p.kind === "others").reduce((n, p) => n + p.share, 0)
    // Diameter of the ring's hole.
    readonly property real hole: Math.min(root.width, root.height) - 2 * root.thickness
    readonly property string percentText: `${Math.round(root.inUseShare * 100)} %`

    // The accessible name; the owner sets another when it is not the session.
    readonly property string sessionLabel: TranslationService.tr("wellbeing.chart", { percent: root.percentText })
    label: root.sessionLabel
    segments: root.parts.map((p, i) => ({ share: p.share, color: root.colorOf(p, i) }))

    Column {
        spacing: 0

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            // Sized to the hole of the ring, so it never touches it.
            size: root.hole >= ThemeService.textSize * 6 ? "display" : root.hole >= ThemeService.textSize * 3.4 ? "lg"
                : root.hole >= ThemeService.textSize * 2.7 ? "normal" : "sm"
            mono: true
            font.weight: Font.DemiBold
            text: root.litPart !== null ? `${Math.round(root.litPart.share * 100)} %` : root.centerText || root.percentText
        }

        TextLabel {
            visible: !root.compact && root.litPart === null && root.centerText === "" && root.hole >= ThemeService.textSize * 5
            anchors.horizontalCenter: parent.horizontalCenter
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("wellbeing.inUse")
        }
    }
}
