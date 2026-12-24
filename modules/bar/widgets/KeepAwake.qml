import QtQuick
import qs.services.config
import qs.services.session

// Keep the screen on (P5-008) through IdleInhibitService: a click holds or
// releases the idle inhibitor. The cup steams while it is on. Hidden
// without Wayland.
//
// Settings: none.
UtilityButton {
    id: root

    property var settings: ({})
    property var screenScope: null
    readonly property bool clickable: root.shown

    shown: IdleInhibitService.available
    icon: IdleInhibitService.active ? "coffee" : "coffee-off"
    tone: IdleInhibitService.active ? "primary" : "normal"
    label: TranslationService.tr("utility.keepAwake")
    Accessible.checkable: true
    Accessible.checked: IdleInhibitService.active

    onClicked: IdleInhibitService.toggle()
}
