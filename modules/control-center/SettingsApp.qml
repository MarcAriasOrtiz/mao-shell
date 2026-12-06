import QtQuick
import QtQuick.Window
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.applications
import qs.services.panels
import qs.services.theme

// One installed settings application (COMPONENT_SPECS.md §21.8): its icon and
// name. A click (or Enter/Space when focused) launches it through
// ApplicationService and closes the panel.
//
// Properties: app (an ApplicationService snapshot).
Item {
    id: root

    property var app: null
    readonly property string imageSource: ApplicationService.iconSource(root.app?.icon ?? "")

    function launch() {
        if (root.app === null)
            return;
        if (ApplicationService.launch(root.app.id) === "")
            PanelService.close("dashboard");
    }

    implicitWidth: row.width + 2 * ThemeService.spacingMd
    implicitHeight: Math.max(icon.height, name.height) + 2 * ThemeService.spacingSm
    width: implicitWidth
    height: implicitHeight
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: root.app?.name ?? ""
    Accessible.onPressAction: root.launch()

    Keys.onReturnPressed: root.launch()
    Keys.onEnterPressed: root.launch()
    Keys.onSpacePressed: root.launch()

    Rectangle {
        id: background

        anchors.fill: parent
        radius: ThemeService.radius
        color: pointer.containsMouse ? ThemeService.surfaceHovered : ThemeService.surface

        Behavior on color {
            ColorAnimation { duration: ThemeService.durationFast }
        }
    }

    FocusRing {
        shown: root.activeFocus
        radius: background.radius
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: ThemeService.spacingSm

        Item {
            id: icon

            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 1.5)
            height: width

            Image {
                id: image

                anchors.fill: parent
                source: root.imageSource
                sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }

            Icon {
                anchors.centerIn: parent
                visible: root.imageSource === "" || image.status === Image.Error
                name: "app"
                size: "normal"
                tone: "muted"
            }
        }

        TextLabel {
            id: name

            anchors.verticalCenter: parent.verticalCenter
            size: "sm"
            text: root.app?.name ?? ""
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.launch()
    }
}
