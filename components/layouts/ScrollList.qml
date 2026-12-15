pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.text
import qs.services.theme

// Scrollable list with keyboard selection.
//
// Properties: ListView's model, delegate and spacing, plus
//   emptyText: shown when the model is empty.
//   label:     accessible name.
//   showCurrent: true (default). false hides the current row's mark, for lists
//              where it only matters while the keyboard is in them.
// The delegate sets its own height, takes `ListView.view.width` and uses
// `ListView.isCurrentItem` for its content. The current row has a filled
// background and an edge mark, so it is not shown by colour alone.
// Signal: activated(index) - Enter or Return on the current row.
//
// Keyboard: Tab, then arrows, Page Up/Down, Home and End. Only visible rows
// are created.
FocusScope {
    id: root

    property alias model: view.model
    property alias delegate: view.delegate
    property alias spacing: view.spacing
    property alias currentIndex: view.currentIndex
    property alias contentY: view.contentY
    readonly property alias count: view.count
    property string emptyText: ""
    property bool showCurrent: true
    property string label: ""

    signal activated(index: int)

    implicitWidth: Math.round(280 * ThemeService.uiScale)
    implicitHeight: Math.round(240 * ThemeService.uiScale)
    opacity: root.enabled ? 1 : ThemeService.disabledOpacity

    ListView {
        id: view

        anchors.fill: parent
        anchors.rightMargin: bar.visible ? bar.width + ThemeService.spacingSm : 0
        focus: true
        activeFocusOnTab: root.enabled
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: ThemeService.durationFast
        highlightResizeDuration: 0

        Accessible.role: Accessible.List
        Accessible.name: root.label

        highlight: Rectangle {
            visible: root.showCurrent
            radius: ThemeService.radiusSm
            color: ThemeService.surfaceHovered

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: parent.height * 0.6
                radius: width / 2
                color: ThemeService.primary
            }
        }

        Keys.onPressed: event => {
            const page = Math.max(1, Math.floor(view.height / Math.max(1, view.currentItem?.height ?? view.height)));
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (view.currentIndex >= 0)
                    root.activated(view.currentIndex);
            } else if (event.key === Qt.Key_PageDown) {
                view.currentIndex = Math.min(view.count - 1, view.currentIndex + page);
            } else if (event.key === Qt.Key_PageUp) {
                view.currentIndex = Math.max(Math.min(0, view.count - 1), view.currentIndex - page);
            } else if (event.key === Qt.Key_Home) {
                view.currentIndex = Math.min(0, view.count - 1);
            } else if (event.key === Qt.Key_End) {
                view.currentIndex = view.count - 1;
            } else {
                return;
            }
            event.accepted = true;
        }
    }

    TextLabel {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        visible: view.count === 0 && root.emptyText !== ""
        tone: "muted"
        text: root.emptyText
    }

    // Position indicator; it can be dragged.
    Rectangle {
        id: bar

        anchors.right: parent.right
        visible: view.visibleArea.heightRatio < 1
        width: 6
        height: Math.max(24, view.visibleArea.heightRatio * view.height)
        y: view.contentHeight > view.height ? (view.contentY - view.originY) / (view.contentHeight - view.height) * (view.height - height) : 0
        radius: width / 2
        color: barPointer.containsMouse || barPointer.pressed ? ThemeService.text : ThemeService.textMuted

        MouseArea {
            id: barPointer

            property real grabOffset: 0

            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            preventStealing: true
            onPressed: mouse => barPointer.grabOffset = mouse.y
            onPositionChanged: mouse => {
                if (!barPointer.pressed)
                    return;
                const y = barPointer.mapToItem(root, 0, mouse.y - barPointer.grabOffset).y + 4;
                const ratio = Math.max(0, Math.min(1, y / Math.max(1, view.height - bar.height)));
                view.contentY = view.originY + ratio * (view.contentHeight - view.height);
            }
        }
    }

    FocusRing {
        shown: view.activeFocus
        radius: ThemeService.radiusSm
    }
}
