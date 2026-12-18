import QtQuick
import QtQuick.Effects
import qs.services.theme

// The lock screen's background (P5-017): a picture (the screen captured
// before locking, or the wallpaper) blurred and darkened, blurred once: its
// owner fades it in and out, which keeps every frame cheap. Shared by the
// lock surfaces and the curtain the session is unlocked under.
//
// Properties: source (an image URL), fallback (used when the source cannot
// be read, such as a capture that was not made), sync (load at once: a
// capture must be shown the moment the lock appears).
Item {
    id: root

    property string source: ""
    property string fallback: ""
    property bool sync: false
    property bool failed: false

    onSourceChanged: root.failed = false
    readonly property bool ready: picture.status === Image.Ready

    Image {
        id: picture

        anchors.fill: parent
        visible: false
        source: root.failed ? root.fallback : root.source
        onStatusChanged: {
            if (picture.status === Image.Error && !root.failed)
                root.failed = true;
        }
        // Blurred: a smaller picture costs less and looks the same.
        sourceSize.width: 960
        fillMode: Image.PreserveAspectCrop
        asynchronous: !root.sync
        cache: false
    }

    MultiEffect {
        anchors.fill: parent
        visible: root.ready
        source: picture
        blurEnabled: true
        blur: 1
        blurMax: 64
        brightness: -0.18
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(ThemeService.surface, 0.35)
    }
}
