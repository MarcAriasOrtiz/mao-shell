pragma ComponentBehavior: Bound

import QtQuick
import qs.components.motion
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.notifications
import qs.services.theme

// Notification indicator (COMPONENT_SPECS.md §22.5): a bell, with the unread count, and
// crossed out in Do Not Disturb or without a server. A click opens the history.
//
// Settings: none.
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    property Component panel: Component {
        NotificationsPanel {}
    }
    // Opening it marks everything as read, so hovering is not enough.
    readonly property bool panelOnHover: false

    readonly property int unread: NotificationService.unreadCount

    width: grid.implicitWidth
    height: grid.implicitHeight

    Accessible.role: Accessible.Button
    Accessible.name: [TranslationService.tr("notifications.title"), DoNotDisturbService.active ? TranslationService.tr("dnd.title") : "", root.unread > 0 ? TranslationService.tr("notifications.unread", { n: root.unread }) : ""].filter(t => t !== "").join(", ")

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            name: DoNotDisturbService.active || !NotificationService.available ? "bell-off" : root.unread > 0 ? "bell-unread" : "bell"
            tone: NotificationService.available ? "normal" : "muted"
            size: "md"
        }

        SmoothNumber {
            id: unreadShown

            target: Math.min(root.unread, 100)
            running: root.visible
        }

        TextLabel {
            visible: root.unread > 0
            text: root.unread > 99 ? "99+" : Math.max(1, Math.round(unreadShown.value))
            size: "sm"
            mono: true
        }
    }
}
