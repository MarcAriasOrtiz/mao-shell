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

    Column {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: RecentFileService.files.slice(0, root.size === "large" ? 6 : 2)

            TextLabel {
                required property var modelData

                width: parent.width
                elide: Text.ElideMiddle
                text: modelData.name
            }
        }

        TextLabel {
            width: parent.width
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("files.trash", { n: TrashService.count })
        }
    }
}
