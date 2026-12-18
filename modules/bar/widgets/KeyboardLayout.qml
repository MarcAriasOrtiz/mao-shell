import QtQuick
import qs.services.config
import qs.services.hyprland
import qs.services.panels

// Keyboard layout (P5-008) through KeyboardLayoutService: the active
// layout's code ("ES"); a click switches every keyboard to the next one.
// Hovering shows a panel with a button per layout (KeyboardCard, P5-029) and
// a right click pins it. Hidden with only one layout (or without hyprctl).
//
// Settings:
//   icon - show the keyboard icon before the code.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null
    readonly property bool clickable: root.shown

    property Component panel: Component {
        KeyboardCard {}
    }
    readonly property bool panelOnClick: false
    property string widgetId: ""

    shown: KeyboardLayoutService.multiple
    icon: (root.settings.icon ?? true) ? "keyboard" : ""
    text: KeyboardLayoutService.label
    label: TranslationService.tr("utility.keyboardLayout", { layout: KeyboardLayoutService.keymap || KeyboardLayoutService.label })

    onClicked: KeyboardLayoutService.next()
    onRightClicked: PanelService.toggle(root.widgetId, root.screenScope?.name ?? "")
}
