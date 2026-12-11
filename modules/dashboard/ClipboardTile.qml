pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.clipboard
import qs.services.config
import qs.services.panels
import qs.services.theme

// Dashboard tile (P5-024): the last copied items (ClipboardService, read when
// the tile appears, never polled). 2×1 shows two, 2×2 six and the whole
// history button; a click on one copies it again and closes the panel.
DashboardBlock {
    id: root

    clickable: false
    icon: "clipboard"
    title: TranslationService.tr("settings.widget.clipboard")
    Component.onCompleted: ClipboardService.refresh()
    // An entry (OptionRow's height with one line).
    readonly property real entryHeight: ThemeService.textSize * 1.4 + 2 * ThemeService.spacingSm

    centerContent: true

    Column {
        width: parent.width

        TextLabel {
            visible: ClipboardService.status === "unavailable" || ClipboardService.items.length === 0
            width: parent.width
            wrapMode: Text.Wrap
            size: "sm"
            tone: "muted"
            text: TranslationService.tr(ClipboardService.status === "unavailable" ? "clipboard.error.unavailable" : "dashboard.clipboard.empty")
        }

        Repeater {
            // As many as fit (above the button at 2×2).
            model: ClipboardService.items.slice(0, Math.max(1, root.rowsThatFit(root.entryHeight, 0, root.size === "large" ? allButton.height : 0)))

            OptionRow {
                required property var modelData

                width: parent.width
                text: modelData.image ? TranslationService.tr("launcher.clip.imageName", { format: modelData.image.format.toUpperCase(), width: modelData.image.width, height: modelData.image.height })
                    : modelData.text.replace(/\s+/g, " ").trim().slice(0, 120)
                onClicked: {
                    if (ClipboardService.copy(modelData.id) === "")
                        PanelService.close("dashboard");
                }
            }
        }

        ActionButton {
            id: allButton

            visible: root.size === "large"
            text: TranslationService.tr("utility.clipboardAll")
            onClicked: PanelService.openLauncher("v ", PanelService.activeScreen)
        }
    }
}
