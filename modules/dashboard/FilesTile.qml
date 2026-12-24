pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.files
import qs.services.panels
import qs.services.theme

// Dashboard tile (P5-024): recent files (two, or six when large) and the
// number of items in the trash, read when it appears (§25). A click opens
// the Files subpanel.
DashboardBlock {
    id: root


    icon: "folder"
    title: TranslationService.tr("files.title")
    onClicked: PanelService.openSubpanel("files")
    Component.onCompleted: {
        RecentFileService.refresh();
        TrashService.refresh();
    }

    centerContent: true

    Column {
        id: list

        // One row of the list (and the trash line below it).
        readonly property real rowHeight: Math.round(ThemeService.textSize * 1.6)

        width: parent.width

        Repeater {
            model: RecentFileService.files.slice(0, Math.max(1, root.rowsThatFit(list.rowHeight, 0, list.rowHeight)))

            TextLabel {
                required property var modelData

                width: parent.width
                height: list.rowHeight
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideMiddle
                text: modelData.name
            }
        }

        TextLabel {
            width: parent.width
            height: list.rowHeight
            verticalAlignment: Text.AlignBottom
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("files.trash", { n: TrashService.count })
        }
    }
}
