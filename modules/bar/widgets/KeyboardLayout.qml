import QtQuick
import qs.services.config
import qs.services.hyprland

// Keyboard layout (P5-008) through KeyboardLayoutService: the active
// layout's code ("ES"); a click switches every keyboard to the next one.
// Hidden with only one layout (or without hyprctl).
//
// Settings:
//   icon - show the keyboard icon before the code.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null
    readonly property bool clickable: root.shown

    shown: KeyboardLayoutService.multiple
    icon: (root.settings.icon ?? true) ? "keyboard" : ""
    text: KeyboardLayoutService.label
    label: TranslationService.tr("utility.keyboardLayout", { layout: KeyboardLayoutService.keymap || KeyboardLayoutService.label })

    onClicked: KeyboardLayoutService.next()
}
