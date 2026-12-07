import QtQuick
import qs.services.clipboard
import qs.services.config
import qs.services.panels

// Clipboard history button (P5-008) through ClipboardService (cliphist): a
// click opens the launcher on the history ("v "), a right click pauses or
// resumes recording; while paused a pause badge is shown next to the icon.
// Hidden without cliphist, wl-paste or wl-copy.
//
// Settings: none.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null
    readonly property bool clickable: root.shown
    readonly property bool paused: !ClipboardService.recordingSetting

    shown: ClipboardService.available
    icon: "clipboard"
    badge: root.paused ? "pause" : ""
    label: [TranslationService.tr("launcher.action.clipboard"), root.paused ? TranslationService.tr("utility.clipboardPaused") : ""].filter(t => t !== "").join(", ")

    onClicked: PanelService.openLauncher("v ", root.screenScope?.name ?? "")
    onRightClicked: SettingsService.apply("clipboard.recording", root.paused)
}
