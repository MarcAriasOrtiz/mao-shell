import QtQuick
import qs.services.config
import qs.services.panels
import qs.services.usage

// Digital wellbeing button (P5-020): today's time in use beside the icon
// (only the icon on a vertical bar); a click opens the panel with today's
// applications and the session (WellbeingCard); hovering shows it too.
//
// Settings: none.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null

    property Component panel: Component {
        WellbeingCard {}
    }
    readonly property bool panelOnClick: false
    property string widgetId: ""

    icon: "wellbeing"
    text: root.vertical || !UsageService.enabled ? "" : UsageService.revision >= 0 ? UsageService.durationText(UsageService.sum("time", "today"), true) : ""
    label: TranslationService.tr("wellbeing.title")

    onClicked: PanelService.toggle(root.widgetId, root.screenScope?.name ?? "")
}
