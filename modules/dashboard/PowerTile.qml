pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config
import qs.services.panels
import qs.services.session

// Dashboard tile (P5-024): the session actions. 1×1 one button that opens
// the power menu; wider, every available action (suspend, log out, restart,
// shut down), named when they fit. Actions that ask first do so over the
// dashboard (SessionService.request); suspend closes it first.
DashboardBlock {
    id: root

    readonly property var buttons: root.narrow
        ? [{ id: "menu", icon: "power", text: TranslationService.tr("dashboard.tile.power") }]
        : SessionService.actions.filter(a => a.available).map(a => ({ id: a.name, icon: a.icon, text: TranslationService.tr(`session.${a.name}`) }))

    function run(id: string) {
        if (id === "menu") {
            PanelService.toggle("power-menu", root.screen);
            return;
        }
        if (id === "suspend")
            PanelService.close("dashboard");
        SessionService.request(id);
    }

    clickable: false
    showHeader: !root.narrow
    icon: "power"
    title: TranslationService.tr("dashboard.tile.power")

    TileRow {
        anchors.fill: parent
        model: root.buttons
        enabled: SessionService.busy === ""
        onActivated: id => root.run(id)
    }
}
