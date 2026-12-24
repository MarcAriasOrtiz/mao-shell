import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.motion
import qs.components.text
import qs.services.theme
import "buttonLogic.js" as Logic

// Icon button, with an optional caption below the icon (navigation sidebars).
//
// Properties:
//   icon:     icon name.
//   text:     caption; "" shows only the icon.
//   label:    accessible name, default `text`.
//   iconSize: "lg" (default) or another Icon size.
//   textSize: "sm" (default) or another TextLabel size, for the text.
//   iconScaling: 1 (default), multiplies the icon size.
//   iconTone: "normal" (default) or another Icon tone while enabled.
//   selected: false (default). The current item of a group: filled background,
//             edge mark and bold caption.
//   hoverStyle: true (default). false where the pointer moves the focus
//             instead (pointed), so only one item is highlighted.
// Signals: pointed() - the pointer moved over it; clicked() - pointer click, or Enter/Return/Space while focused.
Item {
    id: root

    property string icon: ""
    property string text: ""
    property string label: root.text
    property bool selected: false
    property string iconSize: "lg"
    property string textSize: "sm"
    property real iconScaling: 1
    property string iconTone: "normal"

    property bool hoverStyle: true

    signal pointed()
    signal clicked()

    readonly property string visualState: Logic.visualState(root.enabled, false, pointer.pressed || root.keyPressed, root.hoverStyle && pointer.containsMouse)
    readonly property bool raised: root.visualState === "hovered" || root.visualState === "pressed"
    property bool keyPressed: false

    implicitWidth: content.implicitWidth + 2 * ThemeService.spacingSm
    implicitHeight: content.implicitHeight + 2 * ThemeService.spacingSm
    activeFocusOnTab: root.enabled
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: root.label
    Accessible.checkable: root.selected
    Accessible.checked: root.selected
    Accessible.onPressAction: root.activate()

    function activate() {
        if (Logic.canActivate(root.enabled, false))
            root.clicked();
    }

    Rectangle {
        id: background

        anchors.fill: parent
        radius: ThemeService.radius
        color: root.raised || root.selected ? ThemeService.surfaceHovered : "transparent"
        border.width: root.raised ? 1 : 0
        border.color: ThemeService.border

        Behavior on color {
            ColorFade {}
        }
    }

    Rectangle {
        visible: root.selected
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: parent.height * 0.5
        radius: width / 2
        color: ThemeService.primary
    }

    Column {
        id: content

        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.visualState === "pressed" ? 1 : 0
        spacing: ThemeService.spacingSm
        scale: root.visualState === "pressed" ? 0.88 : 1

        Behavior on scale {
            enabled: root.visible

            ElasticAnimation {
                speed: "fast"
            }
        }

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.icon
            size: root.iconSize
            scaling: root.iconScaling
            tone: root.enabled ? root.iconTone : "disabled"
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.text !== ""
            width: root.text === "" ? 0 : Math.min(implicitWidth, Math.max(0, root.width - 2 * ThemeService.spacingSm))
            text: root.text
            size: root.textSize
            font.bold: root.selected
            tone: root.enabled ? "normal" : "disabled"
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: background.radius + ThemeService.focusRingWidth * 2
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
        onPositionChanged: root.pointed()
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
