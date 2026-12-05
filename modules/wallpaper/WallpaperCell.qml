import QtQuick
import qs.components.icons
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.wallpaper

// One image of the selector's grid: its thumbnail (the image itself, scaled,
// while there is none or without a thumbnailer) and its file name. The
// current one has a filled frame; the one awww shows has a check mark.
// Signals: applied() - click. hovered: the pointer is over it.
Item {
    id: root

    required property var modelData
    required property int index
    property bool current: false
    readonly property alias hovered: mouse.containsMouse
    readonly property string thumb: WallpaperService.thumbUrl(root.modelData.key)
    readonly property bool shownNow: WallpaperService.current === root.modelData.path

    signal applied()

    Accessible.role: Accessible.ListItem
    Accessible.name: root.modelData.name
    Accessible.onPressAction: root.applied()

    Rectangle {
        anchors.fill: parent
        anchors.margins: ThemeService.spacingSm / 2
        radius: ThemeService.radius
        color: root.current || root.hovered ? ThemeService.surfaceHovered : "transparent"
        border.width: root.current ? 2 : 0
        border.color: ThemeService.primary

        Rectangle {
            id: frame

            x: ThemeService.spacingSm
            y: ThemeService.spacingSm
            width: parent.width - 2 * ThemeService.spacingSm
            height: Math.round(width * 0.62)
            radius: ThemeService.radiusSm
            color: ThemeService.surfaceElevated
            clip: true

            Image {
                id: image

                anchors.fill: parent
                // Without a thumbnail yet, only when no thumbnailer will make one.
                source: root.thumb !== "" ? root.thumb : WallpaperService.thumbnailer ? "" : `file://${root.modelData.path}`
                sourceSize: Qt.size(width, height)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            Icon {
                anchors.centerIn: parent
                visible: image.status !== Image.Ready
                name: "image"
                size: "lg"
                tone: "muted"
            }

            Rectangle {
                visible: root.shownNow
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: ThemeService.spacingSm
                width: ThemeService.textSize * 1.6
                height: width
                radius: width / 2
                color: ThemeService.primary

                Icon {
                    anchors.centerIn: parent
                    name: "check"
                    size: "sm"
                    label: TranslationService.tr("wallpaper.current")
                }
            }
        }

        TextLabel {
            anchors.top: frame.bottom
            anchors.topMargin: ThemeService.spacingSm
            x: ThemeService.spacingSm
            width: parent.width - 2 * ThemeService.spacingSm
            size: "sm"
            elide: Text.ElideMiddle
            maximumLineCount: 1
            text: root.modelData.name
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.applied()
    }
}
