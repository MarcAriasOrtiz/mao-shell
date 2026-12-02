import QtQuick
import qs.services.theme
import "rangeLogic.js" as Logic

// Horizontal slider. API and keyboard: RangeInput.
//
// The filled part and the handle show the reported value; while dragging, an
// outlined handle shows the value being asked for.
RangeInput {
    id: root

    implicitWidth: 200
    implicitHeight: handle.height + 4

    valueAt: (x, y, previous) => Logic.fromPosition(x - handle.width / 2, root.width - handle.width)

    Rectangle {
        id: track

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 8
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
        width: 12
        height: Math.round(ThemeService.textSize * 1.5)
        radius: width / 2
        color: root.hovered || root.dragging ? ThemeService.text : ThemeService.primary
        border.width: 2
        border.color: ThemeService.surface

        Behavior on x {
            NumberAnimation {
                duration: ThemeService.durationFast
                easing.type: ThemeService.easing
            }
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: ThemeService.radiusSm
    }
}
