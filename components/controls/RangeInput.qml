import QtQuick
import qs.services.theme
import "rangeLogic.js" as Logic

// Shared behaviour of Slider and Dial; not used directly by modules.
//
//   value:     the reported value, 0..1, owned by a service. Never changed here.
//   step:      keyboard step, default 0.05; pointer values are rounded to
//              `precision`, default 0.01.
//   label:     accessible name.
//   target:    the value being asked for while the pointer drags, else `value`.
// Signal: requested(value) - the value the user asks for; repeated while
// dragging, only when it changes. committed(value) - the final one: the button
// was released (not cancelled), or a key was pressed. For actions too costly to
// repeat during a drag.
//
// Keyboard: arrows (one step), Page Up/Down (four), Home and End.
// Mouse wheel: one step per notch (up or right raises it). wheelOnHover:
// false makes it take the wheel only once it has focus (clicked or reached
// with Tab), so a scrolling page under the pointer keeps scrolling.
Item {
    id: root

    property real value: 0
    property real step: 0.05
    property real precision: 0.01
    property string label: ""
    property bool wheelOnHover: true

    signal requested(value: real)
    signal committed(value: real)

    readonly property real shownValue: Logic.clamp(root.value)
    readonly property bool dragging: pointer.pressed
    readonly property real target: root.dragging ? d.dragValue : root.shownValue
    readonly property alias hovered: pointer.containsMouse

    // Value of a pointer position; replaced by each control.
    property var valueAt: (x, y, previous) => root.shownValue

    activeFocusOnTab: root.enabled
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    Accessible.role: Accessible.Slider
    Accessible.name: root.label
    Accessible.description: Logic.percent(root.shownValue)
    Accessible.focusable: root.enabled
    Accessible.onIncreaseAction: root.request(Logic.snap(root.shownValue + root.step, root.step))
    Accessible.onDecreaseAction: root.request(Logic.snap(root.shownValue - root.step, root.step))

    function request(value) {
        if (root.enabled && Math.abs(value - root.shownValue) > 0.0001) {
            root.requested(value);
            root.committed(value);
        }
    }

    QtObject {
        id: d

        property real dragValue: 0
        // Wheel rotation not yet turned into steps (touchpads send less
        // than a notch at a time).
        property real wheelRest: 0

        function drag(x, y, previous) {
            const next = Logic.snap(root.valueAt(x, y, previous), root.precision);
            if (next === d.dragValue)
                return;
            d.dragValue = next;
            root.requested(next);
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => {
            root.forceActiveFocus();
            d.dragValue = root.shownValue;
            d.drag(mouse.x, mouse.y, -1);
        }
        onReleased: {
            if (d.dragValue !== root.shownValue)
                root.committed(d.dragValue);
        }
        onPositionChanged: mouse => {
            if (pointer.pressed)
                d.drag(mouse.x, mouse.y, d.dragValue);
        }
        onWheel: wheel => {
            if (!root.enabled || !(root.wheelOnHover || root.activeFocus)) {
                wheel.accepted = false;
                return;
            }
            const notches = Logic.wheelNotches(wheel.angleDelta.x, wheel.angleDelta.y, d.wheelRest);
            d.wheelRest = notches.rest;
            if (notches.steps !== 0)
                root.request(Logic.snap(root.shownValue + notches.steps * root.step, root.step));
        }
    }

    Keys.onPressed: event => {
        const next = Logic.fromKey(event.key, {
            up: [Qt.Key_Right, Qt.Key_Up],
            down: [Qt.Key_Left, Qt.Key_Down],
            pageUp: Qt.Key_PageUp,
            pageDown: Qt.Key_PageDown,
            home: Qt.Key_Home,
            end: Qt.Key_End
        }, root.shownValue, root.step);
        if (next < 0)
            return;
        event.accepted = true;
        root.request(next);
    }
}
