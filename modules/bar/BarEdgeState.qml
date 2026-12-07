import QtQuick
import qs.components.motion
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
    // Keeps an auto-hide bar revealed, for example while one of its panels
    // is open.
    property bool held: false

    readonly property bool revealed: root.mode === "autohide" && (hover.hovered || hideDelay.running || root.held)
    // Gone at once while true; when it turns false the bar slides back in
    // from its side after `delay` ms (a new wallpaper, ThemeService.reveal).
    property bool away: false
    property int delay: 0

    readonly property real target: Logic.shownThickness(root.mode, hover.hovered || hideDelay.running || root.held, root.full, ThemeService.barIndicatorThickness)
    property real base: root.target
    // 0 (away) to 1.
    property real presence: 1
    readonly property real shown: root.base * root.presence

    // Only an auto-hide bar needs this item to see the pointer. Disabled, it
    // does not take hover events from the widgets underneath.
    enabled: root.mode === "autohide"

    Behavior on base {
        MoveAnimation {}
    }

    onAwayChanged: {
        entrance.stop();
        if (root.away)
            root.presence = 0;
        else if (root.presence < 1)
            entrance.start();
    }

    SequentialAnimation {
        id: entrance

        PauseAnimation {
            duration: root.delay
        }

        NumberAnimation {
            target: root
            property: "presence"
            to: 1
            duration: ThemeService.revealDuration
            easing.type: Easing.OutQuint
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
