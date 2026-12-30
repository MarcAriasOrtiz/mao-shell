import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.theme

// A part of the cleanup that opens and closes (P7-001): its title, a note on
// the right and its content, created when it opens. Click, Space or Enter.
Column {
    id: root

    property string title: ""
    property string note: ""
    property bool expanded: false
    default property Component content: null

    spacing: ThemeService.spacingSm

    Item {
        id: header

        width: parent.width
        height: Math.round(ThemeService.textSize * 2.2)
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: root.title
        Accessible.onPressAction: root.expanded = !root.expanded

        Keys.onPressed: event => {
            if (!event.isAutoRepeat && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
                event.accepted = true;
                root.expanded = !root.expanded;
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: ThemeService.radiusSm
            color: ThemeService.surfaceHovered
            visible: pointer.containsMouse
        }

        FocusRing {
            shown: header.activeFocus
            radius: ThemeService.radiusSm + ThemeService.focusRingWidth * 2
        }

        TextLabel {
            anchors.left: parent.left
            anchors.leftMargin: ThemeService.spacingSm
            anchors.right: noteLabel.left
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: root.title
        }

        TextLabel {
            id: noteLabel

            anchors.right: arrow.left
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            size: "sm"
            tone: "muted"
            mono: true
            text: root.note
        }

        Icon {
            id: arrow

            anchors.right: parent.right
            anchors.rightMargin: ThemeService.spacingSm
            anchors.verticalCenter: parent.verticalCenter
            name: root.expanded ? "chevron-up" : "chevron-down"
            size: "sm"
            tone: "muted"
        }

        MouseArea {
            id: pointer

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    Loader {
        width: parent.width
        active: root.expanded
        visible: root.expanded
        sourceComponent: root.content
    }
}
