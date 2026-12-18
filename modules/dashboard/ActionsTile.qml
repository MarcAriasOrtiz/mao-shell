pragma ComponentBehavior: Bound

import QtQuick
import qs.services.config
import qs.services.notifications
import qs.services.screenshot
import qs.services.session
import qs.services.theme
import "dashboardLogic.js" as Logic

// Dashboard tile (P5-024): the quick actions that exist, icons only when
// wide, with their names when large.
DashboardBlock {
    id: root

    readonly property var actions: Logic.quickActions({ lock: LockService.available, screenshot: ScreenshotService.available, screenshotFolder: ScreenshotService.available, doNotDisturb: NotificationService.available, editBars: true, settings: true })

    clickable: false
    icon: "dashboard"
    title: TranslationService.tr("dashboard.actions")

    centerContent: true

    // Named when the named buttons all fit; centred as a block.
    Flow {
        id: buttons

        // Named: three to a row, as wide as the tile allows.
        readonly property int namedWidth: Math.min(Math.round(ThemeService.textSize * 7.5), Math.floor((root.areaWidth - 2 * spacing) / 3))
        readonly property int namedHeight: Math.round(ThemeService.textSize * 5)
        readonly property int perRowNamed: Math.max(1, Math.floor((root.areaWidth + spacing) / (buttons.namedWidth + spacing)))
        readonly property bool named: root.size === "large"
            && Math.ceil(root.actions.length / buttons.perRowNamed) * (buttons.namedHeight + spacing) - spacing <= root.areaHeight
        readonly property int itemWidth: buttons.named ? buttons.namedWidth : Math.round(ThemeService.textSize * 3)
        readonly property int perRow: Math.max(1, Math.floor((root.areaWidth + spacing) / (buttons.itemWidth + spacing)))

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.actions.length, buttons.perRow) * (buttons.itemWidth + spacing) - spacing
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.actions

            QuickAction {
                id: action

                required property var modelData

                name: action.modelData.name
                icon: action.modelData.icon
                compact: !buttons.named
                width: buttons.itemWidth
            }
        }
    }
}
