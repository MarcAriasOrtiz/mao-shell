import QtQuick
import qs.services.focus

// Reports a window's pointer presses and focus moves to FocusService. Put one
// in each window, above its content: it only watches (a passive point
// handler), so clicks, hover and the wheel still reach what is below.
//
// Usage, as a direct child of the window:
//   FocusWatch {}
Item {
    id: root

    readonly property Item focusedItem: Window.activeFocusItem

    anchors.fill: parent
    z: 1000000

    onFocusedItemChanged: FocusService.focusMoved()

    PointHandler {
        acceptedButtons: Qt.AllButtons
        onActiveChanged: FocusService.pointerUsed()
    }
}
