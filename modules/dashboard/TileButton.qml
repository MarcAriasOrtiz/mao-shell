import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.motion
import qs.components.text
import qs.services.theme

// A button of a dashboard tile (P5-024): an icon with its name below, or the
// icon alone (`compact`, the name is then its accessible name). A toggle
// (`on`) shows its state with a fill and a check mark, not only colour.
// Keyboard: Tab, then Space, Enter or Return.
Item {
    id: root

    property string icon: ""
    property string text: ""
    property bool on: false
    property bool compact: false
    property string iconSize: "md"

    signal clicked()

    implicitWidth: root.compact ? Math.round(ThemeService.textSize * 3) : Math.round(ThemeService.textSize * 7.5)
    implicitHeight: root.compact ? root.implicitWidth : Math.round(ThemeService.textSize * 5)
    activeFocusOnTab: true
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: root.text
    Accessible.checkable: root.on
    Accessible.checked: root.on
    Accessible.onPressAction: root.clicked()

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()

    Rectangle {
        id: background

        anchors.fill: parent
        radius: ThemeService.radius
        color: root.on ? ThemeService.primary : pointer.containsMouse ? ThemeService.surfaceHovered : ThemeService.surface

        Behavior on color {
            ColorFade {}
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: background.radius
    }

    Icon {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: ThemeService.spacingSm
        visible: root.on && !root.compact
        name: "check"
        size: "sm"
        tone: "surface"
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - ThemeService.spacingSm * 2
        spacing: ThemeService.spacingSm

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.icon
            size: root.iconSize
            tone: root.on ? "surface" : "normal"
        }

        TextLabel {
            width: parent.width
            visible: !root.compact
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            size: "sm"
            text: root.text
            color: root.on ? ThemeService.surface : ThemeService.text
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
