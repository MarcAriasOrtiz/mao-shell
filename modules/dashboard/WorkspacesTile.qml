pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import "../bar/widgets"
import qs.services.config
import qs.services.hyprland
import qs.services.theme

// Dashboard tile (P5-024): the workspaces and the active window of the
// panel's monitor (`screen`). Hidden without Hyprland.
DashboardBlock {
    id: root


    clickable: false
    icon: "dashboard"
    title: TranslationService.tr("workspaces.label")

    Column {
        width: parent.width
        spacing: ThemeService.spacingSm

        Workspaces {
            screenScope: ({ name: root.screen })
        }

        TextLabel {
            width: parent.width
            elide: Text.ElideMiddle
            wrapMode: root.size === "large" ? Text.Wrap : Text.NoWrap
            maximumLineCount: root.size === "large" ? 3 : 1
            visible: text !== ""
            text: HyprlandService.windowTitle(root.screen)
        }
    }
}
