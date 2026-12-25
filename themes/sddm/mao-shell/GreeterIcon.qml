import QtQuick
import QtQuick.Effects

// One of mao-shell's icons in a colour of the palette.
Item {
    id: root

    property string name: ""
    property color color: "white"
    property real size: 20

    implicitWidth: root.size
    implicitHeight: root.size

    Image {
        id: image

        anchors.fill: parent
        visible: false
        source: root.name === "" ? "" : `icons/${root.name}.svg`
        sourceSize: Qt.size(root.size * 2, root.size * 2)
    }

    MultiEffect {
        anchors.fill: parent
        source: image
        colorization: 1
        colorizationColor: root.color
    }
}
