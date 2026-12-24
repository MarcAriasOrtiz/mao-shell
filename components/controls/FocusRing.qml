import QtQuick
import qs.services.theme
import qs.services.focus

// The one visible focus indicator shared by every interactive component: an
// outline in `borderFocused`, `focusRingWidth` thick, drawn just outside its
// parent and following its radius. A ring is a shape, so focus is never
// shown by colour alone. It is drawn only while FocusService shows keyboard
// focus, except with `always` (text inputs, where the focus says where
// typing goes).
//
// Usage, inside the focusable item:
//   FocusRing { shown: root.activeFocus; radius: background.radius }
Rectangle {
    id: root

    // Whether the ring is shown, usually the parent's `activeFocus`.
    property bool shown: false
    // Shown even after a pointer press, for text inputs.
    property bool always: false

    anchors.fill: parent
    anchors.margins: -(ThemeService.focusRingWidth * 2)
    radius: 0
    color: "transparent"
    border.width: ThemeService.focusRingWidth
    border.color: ThemeService.borderFocused
    visible: root.shown && (root.always || FocusService.keyboard)
    z: 1
}
