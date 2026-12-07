pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config
import qs.services.panels
import qs.services.screenshot

// Screenshot button (P5-008) through ScreenshotService (flameshot): a click
// captures a region (or the whole screen) at once; hovering shows its panel
// (ScreenshotCard: region or whole screen, wait, clipboard copy, folder) and
// a right click pins it. Hidden without flameshot.
//
// Settings:
//   fullScreen - a click captures the whole screen instead of a region;
//   delay      - seconds before the capture, 0-10 (also the panel's first wait).
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null

    property Component panel: Component {
        ScreenshotCard {
            delay: root.settings.delay ?? 0
        }
    }
    readonly property bool panelOnClick: false
    property string widgetId: ""

    shown: ScreenshotService.available
    icon: "camera"
    tone: ScreenshotService.busy ? "primary" : "normal"
    label: TranslationService.tr("dashboard.action.screenshot")

    // A short wait even without a delay, so the click and the panel are gone.
    onClicked: {
        PanelService.close("");
        ScreenshotService.take(root.settings.fullScreen ? "full" : "region", Math.max(400, (root.settings.delay ?? 0) * 1000));
    }
    onRightClicked: PanelService.toggle(root.widgetId, root.screenScope?.name ?? "")
}
