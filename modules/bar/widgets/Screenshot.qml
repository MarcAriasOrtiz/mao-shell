import QtQuick
import qs.services.config
import qs.services.screenshot

// Screenshot button (P5-008) through ScreenshotService (flameshot): a click
// captures a region (or the whole screen), a right click opens the
// screenshot folder. Hidden without flameshot.
//
// Settings:
//   fullScreen - capture the whole screen instead of choosing a region;
//   delay      - seconds before the capture, 0-10.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null
    readonly property bool clickable: root.shown

    shown: ScreenshotService.available
    icon: "camera"
    tone: ScreenshotService.busy ? "primary" : "normal"
    label: TranslationService.tr("dashboard.action.screenshot")

    // A short wait even without a delay, so the pointer's click is over.
    onClicked: ScreenshotService.take(root.settings.fullScreen ? "full" : "region", Math.max(200, (root.settings.delay ?? 0) * 1000))
    onRightClicked: ScreenshotService.openFolder()
}
