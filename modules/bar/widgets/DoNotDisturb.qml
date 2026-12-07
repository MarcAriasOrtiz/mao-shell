import QtQuick
import qs.services.config
import qs.services.notifications

// Do Not Disturb button (P5-008) through DoNotDisturbService: a click turns
// it on (until turned off) or off. The bell is crossed out while it is on.
//
// Settings: none.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null
    readonly property bool clickable: true

    icon: DoNotDisturbService.active ? "bell-off" : "bell"
    tone: DoNotDisturbService.active ? "primary" : "normal"
    label: TranslationService.tr("dnd.title")
    Accessible.checkable: true
    Accessible.checked: DoNotDisturbService.active

    onClicked: DoNotDisturbService.active ? DoNotDisturbService.turnOff() : DoNotDisturbService.turnOn()
}
