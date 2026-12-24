import QtQuick
import qs.services.theme

// How open a panel is, from 0 to 1, for panels, dashboards and overlays
// (P5-004): opening is elastic (it may pass 1 a little and settle, so a shape
// grows past its size and back), closing is quicker and accelerates out (ThemeService.panelDuration, from Settings → Animations, and its closing share).
// Below the "full" motion level both are instant. Bind `open`, read `value`.
// regrow() opens it again from 0 while it stays open (a panel moving to
// another bar grows out of its new widget).
//
//   Openness { id: openness; open: root.host !== null }
//   width: fullWidth * openness.value
QtObject {
    id: root

    property bool open: false
    // Read it; the animations set it (no binding, which would jump ahead of
    // them).
    property real value: 0
    // Whether it is still moving.
    readonly property bool running: root.opening.running || root.closing.running

    property NumberAnimation opening: NumberAnimation {
        target: root
        property: "value"
        to: 1
        duration: ThemeService.panelDuration
        easing.type: ThemeService.easingElastic
        easing.overshoot: ThemeService.elasticOvershoot
    }

    property NumberAnimation closing: NumberAnimation {
        target: root
        property: "value"
        to: 0
        duration: ThemeService.panelCloseDuration
        easing.type: ThemeService.easingExit
    }

    onOpenChanged: {
        root.opening.stop();
        root.closing.stop();
        if (!ThemeService.moving) {
            root.value = root.open ? 1 : 0;
            return;
        }
        (root.open ? root.opening : root.closing).start();
    }

    function regrow() {
        if (!root.open || !ThemeService.moving)
            return;
        root.closing.stop();
        root.opening.stop();
        root.value = 0;
        root.opening.start();
    }

    Component.onCompleted: root.value = root.open ? 1 : 0
}
