import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.theme

// A block of the General Dashboard: an elevated card with an icon and a title.
// Hovering only highlights it; a click (or Enter/Space when focused) emits
// clicked(), which opens its detail. The content goes inside, below the title.
//
// Properties: icon, title, clickable (default true).
Item {
    id: root

    property string icon: ""
    property string title: ""
    property bool clickable: true
    default property alias content: body.data

    signal clicked()

    implicitHeight: header.height + body.childrenRect.height + 3 * ThemeService.spacingMd
    activeFocusOnTab: root.clickable

    Accessible.role: root.clickable ? Accessible.Button : Accessible.Grouping
    Accessible.name: root.title
    Accessible.onPressAction: root.clicked()

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()

    Rectangle {
        id: background

        anchors.fill: parent
        radius: ThemeService.radius
        color: pointer.containsMouse && root.clickable ? ThemeService.surfaceHovered : ThemeService.surfaceElevated

        Behavior on color {
            ColorAnimation { duration: ThemeService.durationFast }
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: background.radius
    }

    Row {
        id: header

        x: ThemeService.spacingMd
        y: ThemeService.spacingMd
        spacing: ThemeService.spacingSm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: "sm"
            tone: "muted"
        }

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            size: "sm"
            tone: "muted"
        }
    }

    Icon {
        visible: root.clickable
        anchors.right: parent.right
        anchors.rightMargin: ThemeService.spacingMd
        anchors.verticalCenter: header.verticalCenter
        name: "chevron-right"
        size: "sm"
        tone: "muted"
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Item {
        id: body

        x: ThemeService.spacingMd
        y: header.y + header.height + ThemeService.spacingMd
        width: root.width - 2 * ThemeService.spacingMd
        height: body.childrenRect.height
    }
}
