import QtQuick
import qs.services.system

// Holds a SystemMetricsService consumer while `active` (usually the shown
// state of what displays the values), and releases it when destroyed.
QtObject {
    id: root

    property bool active: false
    // Set once, not bound: newKey() gives a new one on every call.
    property string key: ""

    function update() {
        if (root.key === "")
            return;
        if (root.active)
            SystemMetricsService.acquire(root.key);
        else
            SystemMetricsService.release(root.key);
    }

    onActiveChanged: root.update()
    Component.onCompleted: {
        root.key = SystemMetricsService.newKey();
        root.update();
    }
    Component.onDestruction: SystemMetricsService.release(root.key)
}
