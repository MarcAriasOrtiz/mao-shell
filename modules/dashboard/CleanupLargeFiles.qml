pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.text
import qs.services.config
import qs.services.system
import qs.services.theme
import "../../services/system/cleanupLogic.js" as Logic

// The large files of the home (COMPONENT_SPECS.md §42, P7-001): chosen one by
// one, never beforehand, and moved to the trash after a confirmation.
Column {
    id: root

    readonly property var files: CleanupService.large ?? []
    // { path: true }.
    property var chosen: ({})
    readonly property var selection: root.files.filter(f => root.chosen[f.path] === true)
    property string error: ""

    spacing: ThemeService.spacingSm

    function toggle(path: string) {
        root.chosen = Object.assign({}, root.chosen, { [path]: root.chosen[path] !== true });
        root.error = "";
    }

    Note {
        text: TranslationService.tr(CleanupService.large === null ? "cleanup.large.finding" : root.files.length === 0 ? "cleanup.large.none" : "cleanup.large.about")
    }

    ListView {
        id: list

        readonly property real rowHeight: Math.round(ThemeService.textSize * 2.9)

        width: parent.width
        height: Math.min(6, count) * rowHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.files

        delegate: Item {
            id: row

            required property var modelData
            readonly property bool chosen: root.chosen[row.modelData.path] === true

            width: list.width
            height: list.rowHeight
            activeFocusOnTab: true

            Accessible.role: Accessible.CheckBox
            Accessible.name: [name.text, amount.text, folder.text].join(", ")
            Accessible.checkable: true
            Accessible.checked: row.chosen
            Accessible.onToggleAction: root.toggle(row.modelData.path)
            Accessible.onPressAction: root.toggle(row.modelData.path)

            Keys.onPressed: event => {
                if (!event.isAutoRepeat && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
                    event.accepted = true;
                    root.toggle(row.modelData.path);
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: ThemeService.radiusSm
                color: ThemeService.surfaceHovered
                visible: pointer.containsMouse
            }

            // Inside: the list cuts what is out of it.
            FocusRing {
                anchors.margins: 0
                shown: row.activeFocus
                radius: ThemeService.radiusSm
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggle(row.modelData.path)
            }

            CleanupBox {
                id: box

                x: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                checked: row.chosen
            }

            Column {
                anchors.left: box.right
                anchors.leftMargin: ThemeService.spacing
                anchors.right: amount.left
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    id: name

                    width: parent.width
                    elide: Text.ElideMiddle
                    text: row.modelData.name
                }

                TextLabel {
                    id: folder

                    width: parent.width
                    elide: Text.ElideMiddle
                    size: "sm"
                    tone: "muted"
                    text: `${row.modelData.folder} · ${new Date(row.modelData.modified).toLocaleDateString(TranslationService.locale, Locale.ShortFormat)}`
                }
            }

            TextLabel {
                id: amount

                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                mono: true
                size: "sm"
                tone: "muted"
                text: CleanupService.formatSize(row.modelData.bytes)
            }
        }
    }

    Note {
        readonly property var done: CleanupService.discarded

        tone: "normal"
        text: (done?.moved ?? 0) === 0 ? "" : TranslationService.tr(done.moved === 1 ? "cleanup.large.one" : "cleanup.large.done", { n: done.moved, size: CleanupService.formatSize(done.bytes) })
    }

    Note {
        text: root.error
    }

    ActionButton {
        visible: root.files.length > 0
        width: parent.width
        emphasized: root.selection.length > 0
        enabled: root.selection.length > 0
        busy: CleanupService.discarding
        text: root.selection.length === 0 ? TranslationService.tr("cleanup.large.choose")
            : TranslationService.tr("cleanup.large.free", { size: CleanupService.formatSize(Logic.sum(root.selection)) })
        onClicked: {
            const key = CleanupService.requestDiscard(root.selection.map(f => f.path));
            root.error = key === "" ? "" : TranslationService.tr(key);
        }
    }

    component Note: TextLabel {
        width: root.width
        visible: text !== ""
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
    }
}
