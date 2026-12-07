pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.clipboard
import qs.services.config
import qs.services.panels
import qs.services.theme

// Panel of the clipboard widget (P5-008, user request 2026-12-07): the last
// copied items (ClipboardService, read when the panel opens, never polled);
// choosing one copies it again and closes the panel. Below: the whole
// history in the launcher, pause or resume recording (only when mao-shell
// records) and clear (with a confirmation).
Column {
    id: root

    // How many recent items are shown.
    readonly property int shownItems: 8
    property string error: ""

    width: Math.round(ThemeService.textSize * 20)
    spacing: ThemeService.spacing

    Component.onCompleted: ClipboardService.refresh()

    TextLabel {
        size: "lg"
        text: TranslationService.tr("launcher.action.clipboard")
    }

    TextLabel {
        visible: list.count === 0
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: TranslationService.tr(ClipboardService.loading ? "utility.clipboardLoading" : "launcher.clip.empty")
    }

    Column {
        width: parent.width
        spacing: 0

        Repeater {
            id: list

            model: ClipboardService.items.slice(0, root.shownItems)

            OptionRow {
                required property var modelData

                width: parent.width
                text: modelData.image ? TranslationService.tr("launcher.clip.imageName", { format: modelData.image.format.toUpperCase(), width: modelData.image.width, height: modelData.image.height })
                    : modelData.text.replace(/\s+/g, " ").trim().slice(0, 120)
                detail: modelData.image ? modelData.image.size : ""
                onClicked: {
                    root.error = ClipboardService.copy(modelData.id);
                    if (root.error === "")
                        PanelService.close("");
                }
            }
        }
    }

    TextLabel {
        visible: root.error !== ""
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: root.error === "" ? "" : TranslationService.tr(root.error)
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        ActionButton {
            emphasized: true
            text: TranslationService.tr("utility.clipboardAll")
            onClicked: PanelService.openLauncher("v ", PanelService.activeScreen)
        }

        ActionButton {
            visible: ClipboardService.recorder === "mao-shell" || ClipboardService.recorder === "paused"
            text: TranslationService.tr(ClipboardService.recordingSetting ? "utility.clipboardPause" : "utility.clipboardResume")
            onClicked: SettingsService.apply("clipboard.recording", !ClipboardService.recordingSetting)
        }

        ActionButton {
            destructive: true
            enabled: list.count > 0
            text: TranslationService.tr("clipboard.clear.confirm")
            onClicked: root.error = ClipboardService.requestClear()
        }
    }
}
