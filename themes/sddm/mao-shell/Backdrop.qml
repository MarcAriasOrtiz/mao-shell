import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "greeterLogic.js" as Logic

// The background, sharp in the hole of the frame and blurred and tinted under
// the frame, as mao-shell's bars over the desktop. A shade at the left keeps
// the login readable on a light or busy wallpaper.
Item {
    id: root

    required property var look
    // The desktop area inside the frame.
    property rect hole
    property real radius: 0
    // How much of the shade behind the login shows, 0 to 1.
    property real shade: 0

    Rectangle {
        anchors.fill: parent
        color: root.look.surface
    }

    Item {
        id: picture

        anchors.fill: parent

        Image {
            anchors.fill: parent
            source: root.look.background
            sourceSize.width: root.width
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: status === Image.Ready ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: root.look.motion ? 500 : 0
                }
            }
        }

        // Over the image, once it moves.
        Loader {
            id: video

            anchors.fill: parent
            active: root.look.video !== "" && root.look.motion
            asynchronous: true
            // Not its type: naming it here would need QtMultimedia to load.
            readonly property var moving: video.item
            opacity: video.moving?.ready ? 1 : 0
            onActiveChanged: if (video.active) video.setSource("VideoLayer.qml", { source: root.look.video })
            Component.onCompleted: if (video.active) video.setSource("VideoLayer.qml", { source: root.look.video })

            Behavior on opacity {
                NumberAnimation {
                    duration: 600
                }
            }
        }
    }

    Rectangle {
        width: parent.width * 0.38
        height: parent.height
        opacity: root.shade
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop {
                position: 0
                color: Qt.alpha(root.look.surface, 0.9)
            }
            GradientStop {
                position: 0.6
                color: Qt.alpha(root.look.surface, 0.78)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(root.look.surface, 0)
            }
        }
    }

    // Blurred from a small copy, which costs little even for a video.
    ShaderEffectSource {
        id: small

        width: Math.ceil(root.width / 6)
        height: Math.ceil(root.height / 6)
        visible: false
        sourceItem: root.look.blur ? picture : null
        smooth: true
    }

    Item {
        id: holeMask

        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            x: root.hole.x
            y: root.hole.y
            width: root.hole.width
            height: root.hole.height
            radius: root.radius
        }
    }

    MultiEffect {
        anchors.fill: parent
        visible: root.look.blur
        source: small
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: 32
        maskEnabled: true
        maskInverted: true
        maskSource: holeMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            // A little lighter than the surface: a black wallpaper gives a black
            // palette, and the frame would not be seen.
            fillColor: Qt.alpha(Qt.tint(root.look.surface, Qt.alpha(root.look.text, 0.07)), root.look.opacity)
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill

            PathSvg {
                path: Logic.framePath(root.width, root.height, root.hole, root.radius)
            }
        }
    }

    Rectangle {
        x: root.hole.x
        y: root.hole.y
        width: root.hole.width
        height: root.hole.height
        radius: root.radius
        color: "transparent"
        border.width: Math.max(1, root.look.u(1.5))
        border.color: Qt.alpha(root.look.text, 0.22)
    }
}
