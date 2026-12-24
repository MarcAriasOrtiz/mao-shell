pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config
import qs.services.panels
import qs.services.screenshot
import qs.services.theme

// Dashboard tile (P5-024): screenshots. 1×1 a region capture filling the
// tile; 2×1 region, full screen and the screenshots folder, with their names
// when they fit. The dashboard closes first, so it is not captured. Dimmed
// without the capture tool.
DashboardBlock {
    id: root

    readonly property var buttons: root.narrow
        ? [{ id: "region", icon: "camera", text: TranslationService.tr("dashboard.action.screenshot") }]
        : [{ id: "region", icon: "camera", text: TranslationService.tr("utility.screenshotRegion") },
           { id: "full", icon: "image", text: TranslationService.tr("dashboard.screenshot.full") },
           { id: "folder", icon: "folder", text: TranslationService.tr("dashboard.action.screenshotFolder") }]

    function run(id: string) {
        PanelService.close("dashboard");
        if (id === "folder")
            ScreenshotService.openFolder();
        else
            ScreenshotService.take(id, 400);
    }

    clickable: false
    showHeader: !root.narrow
    icon: "camera"
    title: TranslationService.tr("dashboard.tile.screenshot")

    TileRow {
        anchors.fill: parent
        model: root.buttons
        enabled: ScreenshotService.available && !ScreenshotService.busy
        onActivated: id => root.run(id)
    }
}
