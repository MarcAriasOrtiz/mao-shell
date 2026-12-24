import QtQuick
import qs.components.motion
import qs.services.theme
import "rangeLogic.js" as Logic

// Horizontal slider. API and keyboard: RangeInput.
//
// The filled part and the handle show the reported value; while dragging, an
// outlined handle shows the value being asked for.
RangeInput {
    id: root

    implicitWidth: Math.round(200 * ThemeService.uiScale)
    implicitHeight: handle.height + 4

    valueAt: (x, y, previous) => Logic.fromPosition(x - handle.width / 2, root.width - handle.width)

    Rectangle {
        id: track

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Math.max(4, Math.round(8 * ThemeService.uiScale))
        radius: height / 2
        color: ThemeService.surfaceHovered
        border.width: 1
        border.color: ThemeService.border

        Rectangle {
            width: handle.x + handle.width / 2
            height: parent.height
            radius: parent.radius
            color: ThemeService.primary
        }
    }

    Rectangle {
        visible: root.dragging && Math.abs(root.target - root.shownValue) > 0.005
        anchors.verticalCenter: parent.verticalCenter
        x: root.target * (root.width - width)
        width: handle.width
        height: handle.height
        radius: handle.radius
        color: "transparent"
        border.width: 2
        border.color: ThemeService.text
    }

    Rectangle {
        id: handle

        anchors.verticalCenter: parent.verticalCenter
        x: root.shownValue * (root.width - width)
        width: Math.round(12 * ThemeService.uiScale)
        height: Math.round(ThemeService.textSize * 1.5)
        radius: width / 2
        color: root.hovered || root.dragging ? ThemeService.text : ThemeService.primary
        border.width: 2
        border.color: ThemeService.surface

        Behavior on x {
            MoveAnimation { speed: "fast" }
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: ThemeService.radiusSm
    }
}
