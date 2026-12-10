pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config
import qs.services.notifications
import qs.services.screenshot
import qs.services.theme
import "dashboardLogic.js" as Logic

// Dashboard tile (P5-024): the quick actions that exist, icons only when
// wide, with their names when large.
DashboardBlock {
    id: root

    readonly property var actions: Logic.quickActions({ screenshot: ScreenshotService.available, screenshotFolder: ScreenshotService.available, doNotDisturb: NotificationService.available, editBars: true, settings: true })

    clickable: false
    icon: "dashboard"
    title: TranslationService.tr("dashboard.actions")

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.actions

            QuickAction {
                id: action

                required property var modelData

                name: action.modelData.name
                icon: action.modelData.icon
                compact: root.size !== "large"
            }
        }
    }
}
