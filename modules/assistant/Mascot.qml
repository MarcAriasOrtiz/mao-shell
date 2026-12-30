pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services.theme

// The assistant's mascot (COMPONENT_SPECS.md §27.3.1): a dark screen where the
// chosen character, and the other figures, form out of terminal characters.
// Drawn in two passes: mascot.frag, small, says what each character shows, and
// terminal.frag writes them. The character's four drawings are in
// assets/assistant/<character>/: white pieces, red pieces, black gaps and the
// lit eyes in cyan; the colours here replace them.
//
// Properties: character ("none": only the falling code), figure ("calm",
// "listening", "thinking", "speaking", "music", "asleep"), figureHeight (px from the top), look (-1 to
// 1, where the pointer is), radius of the corners, colours ({ back, main, light, accent }). It moves
// only while visible, and is still without animations.
Item {
    id: root

    property string character: "oni"
    property string figure: "calm"
    property real figureHeight: root.height
    property real look: 0
    property real radius: 0
    required property var colours
    readonly property bool moving: root.visible && ThemeService.moving

    readonly property var figures: ["calm", "listening", "thinking", "speaking", "music", "asleep"]
    readonly property int index: Math.max(0, root.figures.indexOf(root.figure))
    readonly property int cellWidth: Math.max(4, Math.round(5 * ThemeService.uiScale))
    readonly property int cellHeight: Math.round(root.cellWidth * 1.6)
    readonly property size grid: Qt.size(Math.max(1, Math.round(root.width / root.cellWidth)), Math.max(1, Math.round(root.height / root.cellHeight)))

    property real time: 2.3
    property real before: 0
    property real now: 0
    property real change: 1
    property real shownLook: 0

    function vec(c: color): vector4d {
        return Qt.vector4d(c.r, c.g, c.b, 1);
    }

    onIndexChanged: {
        root.before = root.now;
        root.now = root.index;
        if (root.moving) {
            root.change = 0;
            turning.restart();
        } else {
            turning.stop();
            root.change = 1;
        }
    }
    Component.onCompleted: {
        root.now = root.index;
        root.before = root.now;
        root.change = 1;
    }

    // From one figure to the next.
    NumberAnimation {
        id: turning

        target: root
        property: "change"
        to: 1
        duration: 1400
    }

    // 30 a second: the characters do not need more.
    Timer {
        interval: 33
        running: root.moving
        repeat: true
        onTriggered: {
            root.time = (root.time + 0.033) % 3600;
            root.shownLook += (root.look - root.shownLook) * 0.09;
        }
    }

    component Face: Image {
        required property string name

        visible: false
        sourceSize: Qt.size(560, 500)
        source: root.character === "none" ? "" : `file://${Quickshell.shellPath(`assets/assistant/${root.character}/${name}.svg`)}`
    }

    Face {
        id: calmFace
        name: "calm"
    }

    Face {
        id: asleepFace
        name: "asleep"
    }

    Face {
        id: speakingFace
        name: "speaking"
    }

    Face {
        id: openFace
        name: "open"
    }

    // 8 rows of 8 characters, from faint to dense.
    Column {
        id: glyphs

        visible: false

        Repeater {
            model: [" .`'·  .", ".·'`,:.-", "-:;,~·÷'", "=+<>r/\\!", "cλv7¬1†т", "ζ3Ψ5ЧЭZ2", "Ξ8Ж&Ш%6Ю", "#M@W0ΞB$"]

            Row {
                id: line

                required property string modelData

                Repeater {
                    model: 8

                    Text {
                        required property int index

                        width: root.cellWidth
                        height: root.cellHeight
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: line.modelData[index]
                        textFormat: Text.PlainText
                        color: "white"
                        font.family: ThemeService.fontMono
                        font.bold: true
                        font.pixelSize: root.cellHeight
                        renderType: Text.NativeRendering
                    }
                }
            }
        }
    }

    ShaderEffectSource {
        id: glyphTexture

        sourceItem: glyphs
        visible: false
        smooth: false
    }

    ShaderEffect {
        id: picture

        readonly property real time: root.time
        readonly property size grid: root.grid
        readonly property real before: root.before
        readonly property real now: root.now
        readonly property real change: root.change
        readonly property real part: Math.min(1, root.figureHeight / Math.max(1, root.height))
        readonly property real aspect: root.cellWidth / root.cellHeight
        readonly property real look: root.shownLook
        readonly property Image calm: calmFace
        readonly property Image asleep: asleepFace
        readonly property Image speaking: speakingFace
        readonly property Image open: openFace

        visible: false
        width: root.grid.width * 4
        height: root.grid.height * 4
        fragmentShader: `file://${Quickshell.shellPath("assets/shaders/mascot.frag.qsb")}`
    }

    ShaderEffectSource {
        id: pictureTexture

        sourceItem: picture
        visible: false
        textureSize: Qt.size(root.grid.width * 4, root.grid.height * 4)
    }

    ShaderEffect {
        readonly property real time: root.time
        readonly property size grid: root.grid
        readonly property size size: Qt.size(root.width, root.height)
        readonly property real radius: root.radius
        readonly property vector4d back: root.vec(root.colours.back)
        readonly property vector4d main_: root.vec(root.colours.main)
        readonly property vector4d light: root.vec(root.colours.light)
        readonly property vector4d accent: root.vec(root.colours.accent)
        readonly property ShaderEffectSource source: pictureTexture
        readonly property ShaderEffectSource glyphs: glyphTexture

        anchors.fill: parent
        fragmentShader: `file://${Quickshell.shellPath("assets/shaders/terminal.frag.qsb")}`
    }
}
