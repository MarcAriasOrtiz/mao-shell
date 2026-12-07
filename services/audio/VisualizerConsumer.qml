import QtQuick
import qs.services.audio

// Holds a VisualizerService consumer while `active` (a bottom bar that shows
// the wave), and releases it when destroyed.
QtObject {
    id: root

    property bool active: false
    property string key: ""

    function update() {
        if (root.key === "")
            return;
        if (root.active)
            VisualizerService.acquire(root.key);
        else
            VisualizerService.release(root.key);
    }

    onActiveChanged: root.update()
    Component.onCompleted: {
        root.key = VisualizerService.newKey();
        root.update();
    }
    Component.onDestruction: VisualizerService.release(root.key)
}
