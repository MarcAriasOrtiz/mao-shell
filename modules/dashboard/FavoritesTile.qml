pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.panels
import qs.services.theme

// Dashboard tile (P5-024): the favourite applications (Settings → Favourite
// applications); a click launches one and closes the panel. Names below the
// icons when large.
DashboardBlock {
    id: root

    readonly property var entries: (ConfigService.values.favorites?.apps ?? []).map(id => ApplicationService.apps.find(a => a.id === id) ?? null).filter(a => a !== null)

    clickable: false
    icon: "apps"
    title: TranslationService.tr("settings.widget.app-menu")

    TextLabel {
        visible: root.entries.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("dashboard.favorites.none")
    }

    centerContent: true

    // Named at 2×2 when the named icons all fit; centred as a block.
    AppGrid {
        id: apps

        readonly property int namedCell: Math.round(ThemeService.textSize * 4.6)
        readonly property int perRowNamed: Math.max(1, Math.floor((root.areaWidth + spacing) / (apps.namedCell + spacing)))
        readonly property bool fitsNamed: Math.ceil(root.entries.length / apps.perRowNamed) * (apps.namedCell + ThemeService.textSize + spacing) - spacing <= root.areaHeight
        readonly property int perRow: Math.max(1, Math.floor((root.areaWidth + spacing) / (apps.cell + spacing)))

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.entries.length, apps.perRow) * (apps.cell + spacing) - spacing
        named: root.size === "large" && apps.fitsNamed
        model: root.entries.map(a => ({ key: a.id, name: a.name, icon: ApplicationService.iconSource(a.icon ?? ""), active: false, id: a.id }))
        onActivated: entry => {
            ApplicationService.launch(entry.id);
            PanelService.close("dashboard");
        }
    }
}
