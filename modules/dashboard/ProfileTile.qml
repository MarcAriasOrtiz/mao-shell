pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config

// Dashboard tile (P5-028): the visual profile, as in Settings → Appearance
// (SettingsService, appearance.profile). Custom is offered only while it is
// in use (choosing a detail in Settings makes it). 4×1: one row; 2×1 and
// 2×2: two columns.
DashboardBlock {
    id: root

    readonly property string profile: ConfigService.values && SettingsService.value("appearance.profile")
    readonly property var profiles: ["minimal", "glass", "balanced", "compact"].concat(root.profile === "custom" ? ["custom"] : [])

    clickable: false
    icon: "brightness"
    title: TranslationService.tr("dashboard.tile.profile")

    TileChoice {
        width: parent.width
        height: root.areaHeight
        columns: root.cells.width >= 4 ? root.profiles.length : root.profiles.length > 4 ? 3 : 2
        label: root.title
        selected: root.profile
        options: root.profiles.map(p => ({ value: p, text: TranslationService.tr(`settings.option.appearance.profile.${p}`) }))
        onChosen: value => SettingsService.apply("appearance.profile", value)
    }
}
