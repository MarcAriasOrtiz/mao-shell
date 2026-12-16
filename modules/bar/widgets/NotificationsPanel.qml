pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.layouts
import qs.components.text
import qs.services.config
import qs.services.notifications
import qs.services.panels
import qs.services.theme
import qs.services.focus
import "../../../services/notifications/notificationLogic.js" as Logic
import "updatesWidgetLogic.js" as Times

// Notification panel (COMPONENT_SPECS.md §22.6, §31.2): Do Not Disturb, and the history
// by application. What is shown here counts as read.
Column {
    id: root

    readonly property int contentWidth: Math.round(380 * ThemeService.uiScale)
    property var expanded: []
    readonly property var rows: Logic.rows(NotificationService.history, root.expanded)
    property double now: Date.now()

    width: root.contentWidth
    spacing: ThemeService.spacing

    function toggleApp(app: string) {
        root.expanded = root.expanded.includes(app) ? root.expanded.filter(a => a !== app) : root.expanded.concat([app]);
    }

    // Hovering only shows the history (§7.2: hover changes nothing); pinning
    // the panel with a click marks everything read.
    readonly property bool pinned: PanelService.mode === "pinned"

    onPinnedChanged: if (root.pinned) NotificationService.markAllRead()
    Component.onCompleted: if (root.pinned) NotificationService.markAllRead()

    Connections {
        target: NotificationService

        function onUnreadCountChanged() {
            root.now = Date.now();
            if (root.pinned && NotificationService.unreadCount > 0)
                Qt.callLater(NotificationService.markAllRead);
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.now = Date.now()
    }

    Item {
        width: parent.width
        height: dndSwitch.height

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: TranslationService.tr("dnd.title")
            size: "xl"
            heading: true
        }

        Toggle {
            id: dndSwitch

            anchors.right: parent.right
            checked: DoNotDisturbService.active
            label: TranslationService.tr("dnd.title")
            onRequested: value => value ? DoNotDisturbService.turnOn() : DoNotDisturbService.turnOff()
        }
    }

    TextLabel {
        visible: DoNotDisturbService.active
        width: parent.width
        tone: "muted"
        text: DoNotDisturbService.endsAt > 0 ? TranslationService.tr("dnd.until", { time: Qt.formatTime(new Date(DoNotDisturbService.endsAt), "HH:mm") }) : TranslationService.tr("dnd.manual")
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: [30, 60, 120]

            delegate: ActionButton {
                required property int modelData

                text: TranslationService.tr(`dnd.${modelData}`)
                onClicked: DoNotDisturbService.turnOnFor(modelData)
            }
        }

        ActionButton {
            text: TranslationService.tr("dnd.tomorrow")
            onClicked: DoNotDisturbService.turnOnUntilTomorrow()
        }
    }

    Item {
        width: parent.width
        height: scheduleSwitch.height

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: TranslationService.tr("dnd.schedule", { from: DoNotDisturbService.settings.from ?? "", to: DoNotDisturbService.settings.to ?? "" })
        }

        Toggle {
            id: scheduleSwitch

            anchors.right: parent.right
            checked: DoNotDisturbService.settings.scheduled ?? false
            label: TranslationService.tr("dnd.schedule", { from: DoNotDisturbService.settings.from ?? "", to: DoNotDisturbService.settings.to ?? "" })
            onRequested: value => DoNotDisturbService.setScheduled(value)
        }
    }

    Item {
        width: parent.width
        height: Math.max(title.height, clearButton.height)

        TextLabel {
            id: title

            anchors.verticalCenter: parent.verticalCenter
            text: TranslationService.tr("notifications.title")
            size: "xl"
            heading: true
        }

        ActionButton {
            id: clearButton

            anchors.right: parent.right
            visible: root.rows.length > 0
            text: TranslationService.tr("notifications.clear")
            onClicked: NotificationService.clearHistory()
        }
    }

    TextLabel {
        visible: ["disabled", "busy", "unavailable"].includes(NotificationService.status)
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: visible ? TranslationService.tr(`notifications.${NotificationService.status}`) : ""
    }

    ScrollList {
        id: list

        readonly property int headerHeight: Math.round(ThemeService.textSize * 2.6)

        width: parent.width
        implicitHeight: Math.max(list.headerHeight * 2, Math.min(Math.round(420 * ThemeService.uiScale), list.total))
        // Rows have different heights: an estimate is enough to size the list.
        readonly property real total: root.rows.reduce((sum, r) => sum + (r.header ? list.headerHeight : list.headerHeight * 1.6), 0)
        label: TranslationService.tr("notifications.title")
        emptyText: TranslationService.tr("notifications.none")
        showCurrent: list.activeFocus && FocusService.keyboard
        model: root.rows.length
        onActivated: index => root.toggleApp(root.rows[index]?.app ?? "")

        delegate: Item {
            id: row

            required property int index
            readonly property var rowData: root.rows[row.index] ?? null
            readonly property var entry: row.rowData?.entry ?? null
            readonly property bool header: row.rowData?.header ?? false

            width: ListView.view?.width ?? 0
            height: row.header ? list.headerHeight : texts.height + ThemeService.spacing

            Accessible.role: Accessible.ListItem
            Accessible.name: row.header ? `${row.rowData.app}, ${row.rowData.count}` : `${row.entry?.summary ?? ""}. ${row.entry?.body ?? ""}`
            Accessible.onPressAction: root.toggleApp(row.rowData?.app ?? "")

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleApp(row.rowData?.app ?? "")
            }

            Item {
                visible: row.header
                anchors.fill: parent

                TextLabel {
                    anchors.left: parent.left
                    anchors.leftMargin: ThemeService.spacingSm
                    anchors.right: headerButtons.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: !row.header ? "" : `${row.rowData.app || TranslationService.tr("notifications.unknownApp")}${row.rowData.count > 1 ? ` · ${row.rowData.count}` : ""}`
                    font.bold: true
                }

                Row {
                    id: headerButtons

                    anchors.right: parent.right
                    anchors.rightMargin: ThemeService.spacing
                    anchors.verticalCenter: parent.verticalCenter

                    IconButton {
                        visible: (row.rowData?.count ?? 0) > 1
                        icon: row.rowData?.open ? "chevron-up" : "chevron-down"
                        iconSize: "normal"
                        label: TranslationService.tr(row.rowData?.open ? "notifications.collapse" : "notifications.expand")
                        onClicked: root.toggleApp(row.rowData?.app ?? "")
                    }

                    IconButton {
                        visible: (row.rowData?.app ?? "") !== ""
                        icon: "bell"
                        iconSize: "normal"
                        selected: DoNotDisturbService.isException(row.rowData?.app ?? "")
                        label: TranslationService.tr("notifications.exception")
                        onClicked: DoNotDisturbService.toggleException(row.rowData?.app ?? "")
                    }

                    IconButton {
                        icon: "trash"
                        iconSize: "normal"
                        label: TranslationService.tr("notifications.remove")
                        onClicked: NotificationService.removeApp(row.rowData?.app ?? "")
                    }
                }
            }

            Column {
                id: texts

                visible: !row.header
                x: ThemeService.spacingSm
                width: parent.width - 2 * ThemeService.spacing

                Item {
                    width: parent.width
                    height: summary.height

                    Icon {
                        id: kindIcon

                        readonly property string kind: row.entry?.kind ?? "info"

                        anchors.verticalCenter: parent.verticalCenter
                        visible: kind !== "info"
                        width: visible ? implicitWidth : 0
                        name: kind === "error" ? "error" : "warning"
                        tone: kind === "error" ? "error" : "warning"
                        size: "sm"
                        label: visible ? TranslationService.tr(`notifications.kind.${kind}`) : ""
                    }

                    TextLabel {
                        id: summary

                        anchors.left: kindIcon.right
                        anchors.leftMargin: kindIcon.visible ? ThemeService.spacingSm : 0
                        anchors.right: when.left
                        anchors.rightMargin: ThemeService.spacing
                        text: row.entry?.summary ?? ""
                    }

                    TextLabel {
                        id: when

                        readonly property var ago: Times.ago((root.now - (row.entry?.time ?? root.now)) / 60000)

                        anchors.right: parent.right
                        text: TranslationService.tr(ago.key, { n: ago.n })
                        size: "sm"
                        tone: "muted"
                    }
                }

                TextLabel {
                    visible: text !== ""
                    width: parent.width
                    text: row.entry?.body ?? ""
                    size: "sm"
                    tone: "muted"
                    wrapMode: Text.Wrap
                    maximumLineCount: row.rowData?.open ? 6 : 2
                }
            }
        }
    }
}
