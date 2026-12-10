pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.notifications
import qs.services.panels
import qs.services.theme

// Dashboard tile (P5-024): the notifications.
//   1×1  the bell with how many are unread, and Do Not Disturb;
//   2×1  the newest one and the unread count;
//   4×1  the newest two side by side;
//   2×2  the newest five.
// Option `show`: every notification in the history, or only the unread ones.
// Looking does not mark them read; a click opens the history as a subpanel,
// which does.
DashboardBlock {
    id: root

    readonly property var entries: NotificationService.history.filter(e => root.options.show !== "unread" || !e.read)
    readonly property int count: root.size === "large" ? 5 : root.cells.width >= 4 ? 2 : 1

    icon: DoNotDisturbService.active ? "bell-off" : NotificationService.unreadCount > 0 ? "bell-unread" : "bell"
    title: NotificationService.unreadCount > 0 ? TranslationService.tr("notifications.unread", { n: NotificationService.unreadCount })
        : TranslationService.tr("notifications.title")
    onClicked: PanelService.openSubpanel("notifications")

    // 1×1: the bell, the count and Do Not Disturb.
    Column {
        visible: root.narrow
        width: parent.width
        spacing: ThemeService.spacingSm

        TextLabel {
            font.pixelSize: Math.round(ThemeService.textSizeXl * 1.6)
            mono: true
            text: `${NotificationService.unreadCount}`
        }

        IconButton {
            icon: "bell-off"
            iconSize: "md"
            selected: DoNotDisturbService.active
            label: TranslationService.tr("dnd.title")
            onClicked: DoNotDisturbService.active ? DoNotDisturbService.turnOff() : DoNotDisturbService.turnOn()
        }
    }

    Grid {
        visible: !root.narrow
        width: parent.width
        columns: root.cells.width >= 4 ? 2 : 1
        columnSpacing: ThemeService.spacingLg
        rowSpacing: ThemeService.spacingSm

        Repeater {
            model: root.entries.slice(0, root.count)

            Column {
                id: entry

                required property var modelData

                width: root.cells.width >= 4 ? (parent.width - ThemeService.spacingLg) / 2 : parent.width

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    size: "sm"
                    tone: "muted"
                    text: entry.modelData.appName || TranslationService.tr("notifications.unknownApp")
                }

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    font.bold: !entry.modelData.read
                    text: entry.modelData.summary
                }

                TextLabel {
                    visible: root.size === "wide" && text !== ""
                    width: parent.width
                    elide: Text.ElideRight
                    size: "sm"
                    text: entry.modelData.body
                }
            }
        }

        TextLabel {
            visible: root.entries.length === 0
            size: "sm"
            tone: "muted"
            text: TranslationService.tr(NotificationService.available ? "notifications.none" : "notifications.unavailable")
        }
    }
}
