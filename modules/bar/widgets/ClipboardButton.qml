import QtQuick
import qs.services.clipboard
import qs.services.config
import qs.services.panels

// Clipboard history button (P5-008) through ClipboardService (cliphist):
// hovering shows the last copied items (ClipboardCard) and a click pins
// them, to copy one again; a right click pauses or resumes recording when
// mao-shell records. While paused a pause badge is shown next to the icon.
// Hidden without cliphist, wl-paste or wl-copy.
//
// Settings: none.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null

    property Component panel: Component {
        ClipboardCard {}
    }
    readonly property bool panelOnClick: false
    property string widgetId: ""
    readonly property bool paused: ClipboardService.recorder === "paused"

    shown: ClipboardService.available
    icon: "clipboard"
    badge: root.paused ? "pause" : ""
    label: [TranslationService.tr("launcher.action.clipboard"), root.paused ? TranslationService.tr("utility.clipboardPaused") : ""].filter(t => t !== "").join(", ")

    onClicked: PanelService.toggle(root.widgetId, root.screenScope?.name ?? "")
    onRightClicked: {
        if (ClipboardService.recorder === "mao-shell" || root.paused)
            SettingsService.apply("clipboard.recording", root.paused);
    }
}
