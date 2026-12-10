pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.panels
import qs.services.theme

// Dashboard tile (P5-024): the running applications (WindowService), on the
// panel's monitor or all of them (option `monitor`). A click focuses one and
// closes the panel; the focused one is marked. Names below the icons when
// large.
DashboardBlock {
    id: root

    readonly property var groups: WindowService.groups(root.options.monitor === "all" ? "" : root.screen, true)

    clickable: false
    icon: "apps"
    title: TranslationService.tr("settings.widget.open-apps")

    TextLabel {
        visible: root.groups.length === 0
        width: parent.width
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("dashboard.openApps.none")
    }

    AppGrid {
        width: parent.width
        named: root.size === "large"
        model: root.groups.map(g => ({ key: g.key, name: ApplicationService.apps.find(a => a.id === g.appId)?.name ?? g.appId,
            icon: ApplicationService.applicationIcon(g.appId), active: g.active, group: g }))
        onActivated: entry => {
            WindowService.focusGroup(entry.group);
            PanelService.close("dashboard");
        }
    }
}
