import QtQuick
import Quickshell.Widgets
import qs.components.icons
import qs.services.theme

// Cover of a track, or a music icon while there is none or it cannot be
// loaded. Decoded asynchronously, never larger than it is shown.
//
// Properties: source (URL, "" for none), iconSize.
ClippingRectangle {
    id: root

    property string source: ""
    property string iconSize: "xl"
    readonly property bool loaded: image.status === Image.Ready

    radius: ThemeService.radiusSm
    color: root.loaded ? "transparent" : ThemeService.surfaceHovered

    Image {
        id: image

        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(Math.ceil(root.width * Screen.devicePixelRatio), Math.ceil(root.height * Screen.devicePixelRatio))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: root.loaded
    }

    Icon {
        anchors.centerIn: parent
        visible: !root.loaded
        name: "music"
        size: root.iconSize
        tone: "muted"
    }
}
