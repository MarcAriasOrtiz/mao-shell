pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.components.icons
import qs.services.applications
import qs.services.config
import qs.services.notifications
import qs.services.theme
import "../../services/notifications/notificationLogic.js" as Logic

// Notification cards (COMPONENT_SPECS.md §22.2–22.4): one per application, growing
// from the bottom of the right bar. A click expands a card to all its
// notifications; nothing expires while the pointer is over them. Those that do
// not fit stay in the history.
Item {
    id: root

    property real maxHeight: 600
    readonly property var groups: Logic.groups(NotificationService.popups)
    readonly property int count: Math.min(root.groups.length, Math.max(1, ConfigService.values.notifications?.maxCards ?? 3))
    property string expandedApp: ""

    width: 360
    height: Math.min(column.height, root.maxHeight)
    clip: true

    HoverHandler {
        id: hover

        enabled: root.visible
    }

    Binding {
        target: NotificationService
        property: "held"
        value: true
        when: hover.hovered && root.visible
        restoreMode: Binding.RestoreValue
    }

    Column {
        id: column

        anchors.bottom: parent.bottom
        width: parent.width
        spacing: ThemeService.spacing

        Repeater {
            // By index, so a new notification does not rebuild the others.
            model: root.count

            delegate: Rectangle {
                id: card

                required property int index
                // The newest card is the lowest.
                readonly property var group: root.groups[root.count - 1 - card.index] ?? null
                readonly property var items: card.group?.items ?? []
                readonly property bool expanded: card.group !== null && root.expandedApp === card.group.app
                readonly property bool critical: card.items.some(n => n.urgency === "critical")
                // The most serious of its notifications.
                readonly property string kind: card.items.some(n => n.kind === "error") ? "error" : card.items.some(n => n.kind === "warning") ? "warning" : "info"
                readonly property string appName: card.group?.app || TranslationService.tr("notifications.unknownApp")

                width: root.width
                height: content.height + 2 * ThemeService.spacingMd
                color: ThemeService.surface
                topLeftRadius: ThemeService.radiusLg
                bottomLeftRadius: ThemeService.radiusLg
                border.width: card.critical ? 1 : 0
                border.color: ThemeService.error

                Accessible.role: Accessible.Notification
                Accessible.name: card.items.length > 0 ? `${card.appName}: ${card.items[0].summary}` : ""

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.expandedApp = card.expanded ? "" : card.group?.app ?? ""
                }

                Column {
                    id: content

                    x: ThemeService.spacingMd
                    y: ThemeService.spacingMd
                    width: parent.width - 2 * ThemeService.spacingMd
                    spacing: ThemeService.spacing

                    Item {
                        width: parent.width
                        height: closeButton.height

                        Image {
                            id: appIcon

                            anchors.verticalCenter: parent.verticalCenter
                            width: visible ? ThemeService.textSize * 1.4 : 0
                            height: ThemeService.textSize * 1.4
                            visible: status === Image.Ready
                            source: ApplicationService.applicationIcon(card.items[0]?.desktopEntry || card.group?.app || "")
                            sourceSize: Qt.size(48, 48)
                            asynchronous: true
                        }

                        TextLabel {
                            id: appLabel

                            anchors.left: appIcon.right
                            anchors.leftMargin: appIcon.visible ? ThemeService.spacingSm : 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, parent.width * 0.4)
                            text: card.appName
                            size: "sm"
                            tone: "muted"
                        }

                        Icon {
                            id: warn

                            anchors.left: appLabel.right
                            anchors.leftMargin: ThemeService.spacingSm
                            anchors.verticalCenter: parent.verticalCenter
                            visible: card.kind !== "info"
                            width: visible ? implicitWidth : 0
                            name: card.kind === "error" ? "error" : "warning"
                            tone: card.kind === "error" ? "error" : "warning"
                            size: "sm"
                            label: card.kind === "info" ? "" : TranslationService.tr(`notifications.kind.${card.kind}`)
                        }

                        // Importance has its own word, apart from what it is.
                        TextLabel {
                            id: important

                            anchors.left: warn.right
                            anchors.leftMargin: visible ? ThemeService.spacingSm : 0
                            anchors.verticalCenter: parent.verticalCenter
                            visible: card.critical
                            width: visible ? implicitWidth : 0
                            text: TranslationService.tr("notifications.important")
                            size: "sm"
                            font.bold: true
                        }

                        TextLabel {
                            anchors.left: important.right
                            anchors.leftMargin: ThemeService.spacingSm
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !card.expanded && card.items.length > 1
                            text: TranslationService.tr("notifications.more", { n: card.items.length - 1 })
                            size: "sm"
                            font.bold: true
                        }

                        IconButton {
                            id: closeButton

                            anchors.right: parent.right
                            icon: "close"
                            iconSize: "sm"
                            label: TranslationService.tr("notifications.close")
                            onClicked: NotificationService.dismissApp(card.group?.app ?? "")
                        }
                    }

                    Repeater {
                        model: card.expanded ? card.items.length : Math.min(1, card.items.length)

                        delegate: Row {
                            id: entry

                            required property int index
                            readonly property var item: card.items[entry.index] ?? null

                            width: content.width
                            spacing: ThemeService.spacing

                            Image {
                                id: picture

                                width: visible ? ThemeService.textSize * 3 : 0
                                height: ThemeService.textSize * 3
                                visible: status === Image.Ready
                                source: entry.item?.image ?? ""
                                // Bounded: the image comes from an application.
                                sourceSize: Qt.size(128, 128)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }

                            Column {
                                width: entry.width - (picture.visible ? picture.width + entry.spacing : 0)
                                spacing: ThemeService.spacingSm

                                TextLabel {
                                    width: parent.width
                                    text: entry.item?.summary ?? ""
                                    font.bold: true
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                }

                                TextLabel {
                                    visible: text !== ""
                                    width: parent.width
                                    text: entry.item?.body ?? ""
                                    wrapMode: Text.Wrap
                                    maximumLineCount: card.expanded ? 10 : 3
                                }

                                Flow {
                                    visible: (entry.item?.actions.length ?? 0) > 0
                                    width: parent.width
                                    spacing: ThemeService.spacingSm

                                    Repeater {
                                        model: entry.item?.actions.length ?? 0

                                        delegate: ActionButton {
                                            required property int index
                                            readonly property var action: entry.item?.actions[index] ?? null

                                            text: action === null ? "" : action.text !== "" && action.id !== "default" ? action.text : TranslationService.tr("notifications.open")
                                            onClicked: NotificationService.invokeAction(entry.item.id, action.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
