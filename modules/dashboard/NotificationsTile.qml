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
    // An entry: the application (small), the summary and, one row high, the
    // body.
    readonly property real entryHeight: ThemeService.textSize * 4
    readonly property int columns: root.cells.width >= 4 ? 2 : 1
    // As many as fit.
    readonly property int count: Math.max(1, root.rowsThatFit(root.entryHeight, ThemeService.spacingSm, 0)) * root.columns

    centerContent: true

    icon: DoNotDisturbService.active ? "bell-off" : NotificationService.unreadCount > 0 ? "bell-unread" : "bell"
    title: NotificationService.unreadCount > 0 ? TranslationService.tr("notifications.unread", { n: NotificationService.unreadCount })
        : TranslationService.tr("notifications.title")
    onClicked: PanelService.openSubpanel("notifications")

    // 1×1: the count and Do Not Disturb, side by side: under it, it was cut.
    Row {
        visible: root.narrow
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: ThemeService.spacingSm

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: Math.round(ThemeService.textSizeXl * 1.6)
            mono: true
            text: `${NotificationService.unreadCount}`
        }

        IconButton {
            anchors.verticalCenter: parent.verticalCenter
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
        columns: root.columns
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
                    visible: text !== ""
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
