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

    AppGrid {
        width: parent.width
        named: root.size === "large"
        model: root.entries.map(a => ({ key: a.id, name: a.name, icon: ApplicationService.iconSource(a.icon ?? ""), active: false, id: a.id }))
        onActivated: entry => {
            ApplicationService.launch(entry.id);
            PanelService.close("dashboard");
        }
    }
}
