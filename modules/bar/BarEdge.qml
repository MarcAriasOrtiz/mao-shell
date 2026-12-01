import QtQuick
import qs.services.theme

// The area of one bar, with three sections laid out along the bar: start
// (left or top), center and end (right or bottom). Horizontal on the top and
// bottom bars, vertical on the left and right bars. Widgets are placed in the
// sections by the widget framework (P2-004).
Item {
    id: root

    // "top", "bottom", "left" or "right".
    required property string edge

    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property alias startSection: start
    readonly property alias centerSection: center
    readonly property alias endSection: end

    Grid {
        id: start

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacing
        anchors {
            left: root.vertical ? undefined : parent.left
            leftMargin: ThemeService.spacingMd
            top: root.vertical ? parent.top : undefined
            topMargin: ThemeService.spacingMd
            verticalCenter: root.vertical ? undefined : parent.verticalCenter
            horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        }
    }

    Grid {
        id: center

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacing
        anchors.centerIn: parent
    }

    Grid {
        id: end

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacing
        anchors {
            right: root.vertical ? undefined : parent.right
            rightMargin: ThemeService.spacingMd
            bottom: root.vertical ? parent.bottom : undefined
            bottomMargin: ThemeService.spacingMd
            verticalCenter: root.vertical ? undefined : parent.verticalCenter
            horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        }
    }
}
