import QtQuick
import qs.services.theme
import "barLogic.js" as Logic

// Visibility state of one bar: its mode, whether an auto-hide bar is revealed,
// and the thickness currently shown (animated with `durationNormal`, instant
// with reduced motion). Its own geometry is the shown strip of the bar, and
// the HoverHandler on it reveals an auto-hide bar; a HoverHandler does not
// take clicks from the widgets underneath.
Item {
    id: root

    // "always", "autohide" or "hidden" (already validated).
    property string mode: "always"
    // Full thickness of the bar.
    property int full: 0

    readonly property bool revealed: root.mode === "autohide" && (hover.hovered || hideDelay.running)
    readonly property real target: Logic.shownThickness(root.mode, hover.hovered || hideDelay.running, root.full, ThemeService.barIndicatorThickness)
    property real shown: root.target

    Behavior on shown {
        NumberAnimation {
            duration: ThemeService.durationNormal
            easing.type: ThemeService.easing
        }
    }

    HoverHandler {
        id: hover

        enabled: root.mode === "autohide"
        onHoveredChanged: {
            if (!hover.hovered)
                hideDelay.restart();
        }
    }

    Timer {
        id: hideDelay

        interval: Logic.HIDE_DELAY_MS
    }
}
