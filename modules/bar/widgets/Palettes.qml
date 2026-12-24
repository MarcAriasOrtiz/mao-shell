import QtQuick
import qs.services.config
import qs.services.panels

// Palettes button (P5-014): a click opens the panel with the Wallust
// variants of the current wallpaper (PalettesCard) to preview and choose
// one; hovering shows it too.
//
// Settings: none.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null

    property Component panel: Component {
        PalettesCard {}
    }
    readonly property bool panelOnClick: false
    property string widgetId: ""

    icon: "palette"
    label: TranslationService.tr("palettes.title")

    onClicked: PanelService.toggle(root.widgetId, root.screenScope?.name ?? "")
}
