pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.layouts
import qs.components.text
import qs.services.config
import qs.services.files
import qs.services.theme
import qs.services.focus

// Files and trash (COMPONENT_SPECS.md §25), the dashboard's "files"
// subpanel: recently used files (open, open their folder), the file manager,
// and the home trash (restore, delete for good, empty; both ask first).
// Not a file manager: everything else is left to the user's own.
//
// Both lists are read when the view opens; there is no polling.
Column {
    id: root

    readonly property int rowHeight: Math.round(ThemeService.textSize * 3.2)

    // The width is the subpanel's (its Loader sets it).
    spacing: ThemeService.spacingMd

    Component.onCompleted: {
        RecentFileService.refresh();
        TrashService.refresh();
    }

    // The translation key of the last action's error, or "".
    property string message: ""

    function show(key: string) {
        root.message = key;
    }

    function ago(ms: real): string {
        return ms > 0 ? new Date(ms).toLocaleString(TranslationService.locale, TranslationService.dateFormat) : "";
    }

    // One row: icon, name and detail, and its buttons.
    component FileRow: Item {
        id: row

        property string icon: "file"
        property string name: ""
        property string detail: ""
        default property alias buttons: actions.data

        width: ListView.view?.width ?? root.width
        height: root.rowHeight

        Accessible.role: Accessible.ListItem
        Accessible.name: `${row.name}, ${row.detail}`

        Icon {
            id: kind

            anchors.left: parent.left
            anchors.leftMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            name: row.icon
        }

        Column {
            anchors.left: kind.right
            anchors.leftMargin: ThemeService.spacing
            anchors.right: actions.left
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter

            TextLabel {
                width: parent.width
                text: row.name
            }

            TextLabel {
                width: parent.width
                size: "sm"
                tone: "muted"
                text: row.detail
                visible: text !== ""
            }
        }

        Row {
            id: actions

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: ThemeService.spacingSm
        }
    }

    // --- Recent files -----------------------------------------------------------
    Item {
        width: root.width
        height: recentTitle.height

        TextLabel {
            id: recentTitle

            text: TranslationService.tr("files.recent")
            font.bold: true
        }

        ActionButton {
            anchors.right: parent.right
            anchors.verticalCenter: recentTitle.verticalCenter
            text: TranslationService.tr("files.fileManager")
            onClicked: root.show(RecentFileService.openFileManager())
        }
    }

    ScrollList {
        width: root.width
        height: Math.max(root.rowHeight, Math.min(RecentFileService.files.length, 5) * root.rowHeight)
        label: TranslationService.tr("files.recent")
        model: RecentFileService.files
        showCurrent: activeFocus && FocusService.keyboard
        emptyText: TranslationService.tr(RecentFileService.status === "unavailable" ? "files.recent.unavailable"
            : RecentFileService.status === "ready" ? "files.recent.none" : "files.loading")
        onActivated: index => root.show(RecentFileService.open(RecentFileService.files[index]?.path ?? ""))

        delegate: FileRow {
            id: recentRow

            required property var modelData

            name: recentRow.modelData.name
            detail: recentRow.modelData.dir

            IconButton {
                icon: "file"
                iconSize: "md"
                label: TranslationService.tr("files.open")
                onClicked: root.show(RecentFileService.open(recentRow.modelData.path))
            }

            IconButton {
                icon: "folder"
                iconSize: "md"
                label: TranslationService.tr("files.openFolder")
                onClicked: root.show(RecentFileService.openFolder(recentRow.modelData.path))
            }
        }
    }

    // --- Trash ---------------------------------------------------------------------
    Item {
        width: root.width
        height: trashTitle.height

        TextLabel {
            id: trashTitle

            text: TranslationService.tr("files.trash", { n: TrashService.count })
            font.bold: true
        }

        ActionButton {
            anchors.right: parent.right
            anchors.verticalCenter: trashTitle.verticalCenter
            text: TranslationService.tr("files.trash.empty")
            destructive: true
            enabled: TrashService.count > 0
            busy: TrashService.busy
            onClicked: root.show(TrashService.requestEmpty())
        }
    }

    ScrollList {
        width: root.width
        height: Math.max(root.rowHeight, Math.min(TrashService.items.length, 5) * root.rowHeight)
        label: TranslationService.tr("files.trash", { n: TrashService.count })
        model: TrashService.items
        showCurrent: activeFocus && FocusService.keyboard
        emptyText: TranslationService.tr(TrashService.status === "ready" ? "files.trash.none"
            : TrashService.status === "error" ? "files.trash.error.failed" : "files.loading")

        delegate: FileRow {
            id: trashRow

            required property var modelData

            icon: trashRow.modelData.dir ? "folder" : "file"
            name: trashRow.modelData.name
            detail: trashRow.modelData.path === "" ? root.ago(trashRow.modelData.deleted)
                : `${trashRow.modelData.path.slice(0, trashRow.modelData.path.lastIndexOf("/")) || "/"} · ${root.ago(trashRow.modelData.deleted)}`

            IconButton {
                icon: "back"
                iconSize: "md"
                label: TranslationService.tr("files.trash.restore")
                enabled: trashRow.modelData.path !== "" && !TrashService.busy
                onClicked: root.show(TrashService.restore(trashRow.modelData.name))
            }

            IconButton {
                icon: "trash"
                iconSize: "md"
                label: TranslationService.tr("files.trash.delete")
                enabled: !TrashService.busy
                onClicked: root.show(TrashService.requestDelete(trashRow.modelData.name))
            }
        }
    }

    TextLabel {
        id: error

        width: root.width
        wrapMode: Text.Wrap
        tone: "muted"
        readonly property string key: root.message !== "" ? root.message : TrashService.error
        visible: text !== ""
        text: error.key === "" ? "" : TranslationService.tr(error.key)
    }
}
