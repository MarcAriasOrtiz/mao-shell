import QtQuick
import qs.components.controls
import qs.components.text
import qs.services.theme
import "buttonLogic.js" as Logic

// Themed push button.
//
// Properties:
//   text:       label.
//   emphasized: false (default). true marks the main action of a group: a
//               `primary` outline is always drawn and the label is bold. The
//               label keeps the text colour, whose contrast is guaranteed
//               (`primary` is only guaranteed for indicators).
//   destructive: false (default). true draws an `error` outline; the label must
//               name the action.
//   busy:       false (default). true while the action it started has not
//               been confirmed; the button ignores input and shows "…".
//   enabled:    Item's own; a disabled button is dimmed with
//               `disabledOpacity`, uses the disabled text tone and ignores
//               input.
// Signal: clicked() - pointer click, or Enter/Return/Space while focused.
//
// States are not shown by colour alone: hover adds an outline, a press moves
// the content down by one pixel, focus draws the FocusRing, disabled dims the
// whole button and busy replaces the label. Transitions use `durationFast`
// (instant with reduced motion). The button takes keyboard focus with Tab.
Item {
    id: root

    property string text: ""
    property bool emphasized: false
    property bool destructive: false
    property bool busy: false

    signal clicked()

    readonly property string visualState: Logic.visualState(root.enabled, root.busy, pointer.pressed || root.keyPressed, pointer.containsMouse)
    property bool keyPressed: false

    implicitWidth: label.implicitWidth + 2 * ThemeService.spacingMd
    implicitHeight: Math.max(label.implicitHeight + 2 * ThemeService.spacingSm, ThemeService.barThickness - 2 * ThemeService.spacingSm)
    activeFocusOnTab: root.enabled
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: root.text
    Accessible.onPressAction: root.activate()

    function activate() {
        if (Logic.canActivate(root.enabled, root.busy))
            root.clicked();
    }

    Rectangle {
        id: background

        anchors.fill: parent
        radius: ThemeService.radius
        color: root.visualState === "hovered" || root.visualState === "pressed" ? ThemeService.surfaceHovered : ThemeService.surfaceElevated
        border.width: root.emphasized || root.destructive || root.visualState === "hovered" || root.visualState === "pressed" ? 1 : 0
        border.color: root.destructive ? ThemeService.error : root.emphasized ? ThemeService.primary : ThemeService.border

        Behavior on color {
            ColorAnimation {
                duration: ThemeService.durationFast
            }
        }
    }

    TextLabel {
        id: label

        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.visualState === "pressed" ? 1 : 0
        text: root.busy ? "…" : root.text
        tone: root.enabled ? "normal" : "disabled"
        font.bold: root.emphasized
    }

    FocusRing {
        shown: root.activeFocus
        radius: background.radius + ThemeService.focusRingWidth * 2
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        enabled: Logic.canActivate(root.enabled, root.busy)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
    }

    Keys.onPressed: event => {
        if (Logic.isActivationKey(event.key, { enter: Qt.Key_Enter, ret: Qt.Key_Return, space: Qt.Key_Space }) && !event.isAutoRepeat) {
            root.keyPressed = true;
            event.accepted = true;
        }
    }
    Keys.onReleased: event => {
        if (Logic.isActivationKey(event.key, { enter: Qt.Key_Enter, ret: Qt.Key_Return, space: Qt.Key_Space }) && !event.isAutoRepeat && root.keyPressed) {
            root.keyPressed = false;
            event.accepted = true;
            root.activate();
        }
    }
    onActiveFocusChanged: {
        if (!root.activeFocus)
            root.keyPressed = false;
    }
}
