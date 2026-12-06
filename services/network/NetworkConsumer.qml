import QtQuick
import qs.services.network

// Holds NetworkService's traffic reading (`traffic`) and Wi-Fi scanning
// (`scan`) while they are shown, and releases them when destroyed.
QtObject {
    id: root

    property bool traffic: false
    property bool scan: false
    // Set once, not bound: newKey() gives a new one on every call.
    property string key: ""

    function update() {
        if (root.key !== "")
            NetworkService.consume(root.key, root.traffic, root.scan);
    }

    // Later: it may run inside a binding on the state that scanning changes.
    onTrafficChanged: Qt.callLater(root.update)
    onScanChanged: Qt.callLater(root.update)
    Component.onCompleted: {
        root.key = NetworkService.newKey();
        Qt.callLater(root.update);
    }
    Component.onDestruction: NetworkService.consume(root.key, false, false)
}
