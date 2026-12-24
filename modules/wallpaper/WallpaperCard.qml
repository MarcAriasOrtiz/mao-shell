import QtQuick
import qs.components.icons
import qs.components.motion
import qs.services.config
import qs.services.theme
import qs.services.wallpaper

// One card of the selector's carousel: a slanted frame (a parallelogram)
// with the image upright inside it. The selected card is wider and taller;
// the one awww shows has a check mark. The "random" entry shows the image it
// will apply (`image`) with the shuffle badge.
// Signals: applied() - click; pointed() - the pointer entered or moved over
// it. hovered: the pointer is over it.
Item {
    id: root

    required property var modelData
    required property int index
    // The image shown: the entry's own, or the random pick.
    property var image: null
    property bool current: false
    // Full size of the selected card; the others are narrower and shorter.
    property real fullWidth: Math.round(400 * ThemeService.uiScale)
    property real fullHeight: Math.round(300 * ThemeService.uiScale)
    property real sideWidth: Math.round(160 * ThemeService.uiScale)
    // Horizontal slant: how far the top edge sits right of the bottom one,
    // per pixel of height.
    property real slant: 0.32
    // Off while the carousel jumps between copies of itself, so the jump
    // does not show.
    property bool animated: true

    readonly property alias hovered: mouse.containsMouse
    readonly property bool random: root.modelData.random === true
    // A Wallpaper Engine background (EngineService) instead of an image.
    readonly property bool animatedImage: root.image?.engine !== undefined
    readonly property bool unsupported: root.animatedImage && !root.image.supported
    readonly property string thumb: root.image === null ? "" : root.animatedImage ? (root.image.preview === "" ? "" : `file://${root.image.preview}`)
        : WallpaperService.thumbUrl(root.image.key)
    readonly property bool shownNow: !root.random && (root.animatedImage ? EngineService.current === root.modelData.engine : WallpaperService.current === root.modelData.path)

    signal applied()
    signal pointed()

    width: root.current ? root.fullWidth : root.sideWidth
    height: root.fullHeight

    Behavior on width {
        enabled: root.animated
        MoveAnimation {}
    }

    Accessible.role: Accessible.ListItem
    Accessible.name: root.random ? TranslationService.tr("wallpaper.random") : root.unsupported ? `${root.modelData.name} · ${TranslationService.tr("wallpaper.engine.unsupported")}` : root.modelData.name
    Accessible.onPressAction: root.applied()

    Item {
        id: frame

        readonly property real h: root.current ? root.fullHeight : Math.round(root.fullHeight * 0.84)

        width: parent.width
        height: frame.h
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        opacity: root.unsupported ? 0.45 : root.current || root.hovered ? 1 : 0.78
        // A shear around the centre: the clip follows it, so the card is a
        // parallelogram on screen.
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1, -root.slant, 0, root.slant * frame.h / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        }

        Behavior on height {
            enabled: root.animated
            MoveAnimation {}
        }
        Behavior on opacity {
            FadeAnimation {}
        }

        Rectangle {
            anchors.fill: parent
            color: ThemeService.surfaceElevated
        }

        // The opposite shear, so the image stands upright and covers the
        // whole parallelogram (from half the slant left of the frame to half
        // the slant right of it, on screen).
        Item {
            x: -root.slant * frame.h
            width: frame.width + root.slant * frame.h
            height: frame.h
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, root.slant, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }

            Image {
                id: picture

                anchors.fill: parent
                // Without a thumbnail yet, the image itself only when no
                // thumbnailer will make one.
                source: root.image === null ? "" : root.thumb !== "" ? root.thumb
                    : WallpaperService.thumbnailer || root.animatedImage ? "" : `file://${root.image.path}`
                sourceSize: Qt.size(512, 512)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            Icon {
                anchors.centerIn: parent
                visible: picture.status !== Image.Ready && !root.random
                name: "image"
                size: "lg"
                tone: "muted"
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: root.current ? 3 : root.hovered ? 2 : 1
            border.color: root.current ? ThemeService.primary : root.hovered ? ThemeService.borderFocused : ThemeService.border
        }
    }

    // Badges stay upright, inside the slanted frame's top right.
    Rectangle {
        visible: root.random || root.shownNow || root.unsupported
        x: root.width - width - ThemeService.spacingMd + (root.current ? 0 : -root.slant * frame.h * 0.1)
        y: (root.height - frame.h) / 2 + ThemeService.spacingMd
        width: (root.random ? ThemeService.textSize * 2.4 : ThemeService.textSize * 1.7)
        height: width
        radius: width / 2
        color: root.random || root.unsupported ? ThemeService.surface : ThemeService.primary
        border.width: root.random ? 2 : 0
        border.color: ThemeService.primary

        Icon {
            anchors.centerIn: parent
            name: root.random ? "shuffle" : root.unsupported ? "warning" : "check"
            size: root.random ? "md" : "sm"
            tone: root.random ? "primary" : root.unsupported ? "warning" : "normal"
            label: root.random ? TranslationService.tr("wallpaper.random") : TranslationService.tr(root.unsupported ? "wallpaper.engine.unsupported" : "wallpaper.current")
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.applied()
        onEntered: root.pointed()
        onPositionChanged: root.pointed()
    }
}
