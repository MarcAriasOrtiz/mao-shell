import QtQuick
import QtMultimedia

// The moving background: loops without sound (it has no audio output). Loaded
// apart, so a system without QtMultimedia keeps the image.
Item {
    id: root

    property url source
    readonly property bool ready: player.playbackState === MediaPlayer.PlayingState && player.position > 0

    MediaPlayer {
        id: player

        source: root.source
        videoOutput: output
        loops: MediaPlayer.Infinite
    }

    VideoOutput {
        id: output

        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }

    Component.onCompleted: player.play()
}
