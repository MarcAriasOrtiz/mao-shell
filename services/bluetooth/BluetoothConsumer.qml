import QtQuick
import qs.services.bluetooth

// Keeps BluetoothService discovering devices while `scan` is true and it exists.
QtObject {
    id: root

    property bool scan: false
    // Set once, not bound: newKey() gives a new one on every call.
    property string key: ""

    function update() {
        if (root.key !== "")
            BluetoothService.consume(root.key, root.scan);
    }

    // Later: it may run inside a binding on the state that scanning changes.
    onScanChanged: Qt.callLater(root.update)
    Component.onCompleted: {
        root.key = BluetoothService.newKey();
        Qt.callLater(root.update);
    }
    Component.onDestruction: {
        BluetoothService.consume(root.key, false);
        // scan may still change while its parent is destroyed.
        root.key = "";
    }
}
