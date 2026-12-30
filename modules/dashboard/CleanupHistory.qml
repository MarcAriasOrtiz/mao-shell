pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.system
import qs.services.theme

// The cleanups made (COMPONENT_SPECS.md §42, P7-001): when, what and how much
// was freed, the newest first, and the sum.
Column {
    id: root

    readonly property var entries: CleanupService.history

    spacing: ThemeService.spacingSm

    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: root.entries.length === 0 ? TranslationService.tr("cleanup.history.none")
            : TranslationService.tr("cleanup.history.total", { size: CleanupService.formatSize(root.entries.reduce((all, e) => all + e.freed, 0)) })
    }

    ListView {
        id: list

        readonly property real rowHeight: Math.round(ThemeService.textSize * 2.9)

        width: parent.width
        height: Math.min(5, count) * rowHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.entries

        delegate: Item {
            id: row

            required property var modelData

            width: list.width
            height: list.rowHeight

            Column {
                anchors.left: parent.left
                anchors.leftMargin: ThemeService.spacingSm
                anchors.right: amount.left
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    text: new Date(row.modelData.time).toLocaleString(TranslationService.locale, TranslationService.dateFormat)
                }

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    size: "sm"
                    tone: "muted"
                    text: row.modelData.ids.map(id => CleanupService.nameOf(id)).join(", ")
                }
            }

            TextLabel {
                id: amount

                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                mono: true
                size: "sm"
                text: CleanupService.formatSize(row.modelData.freed)
            }
        }
    }
}
