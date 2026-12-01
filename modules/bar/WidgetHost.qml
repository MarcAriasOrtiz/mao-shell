import Quickshell
import QtQuick

// Loads one widget and isolates its failures: a widget that fails to compile
// or instantiate is logged and takes no space, and the rest of the bar keeps
// working. The widget's root Item receives `settings` (merged with its
// defaults), `vertical` (left and right bars) and `screenScope`.
Item {
    id: root

    // Normalized entry from widgetLogic.normalize: { type, id, section, settings, path }.
    required property var widget
    required property bool vertical
    required property var screenScope

    // "loading", "active" or "failed".
    readonly property string status: d.status

    implicitWidth: d.instance ? d.instance.implicitWidth : 0
    implicitHeight: d.instance ? d.instance.implicitHeight : 0
    visible: d.instance !== null

    QtObject {
        id: d

        property string status: "loading"
        property Item instance: null
        property var component: null
        property bool alive: true

        function where(): string {
            return `widget "${root.widget.id}" (${root.widget.type}) on "${root.screenScope?.name ?? ""}"`;
        }

        function finish() {
            if (!d.alive || d.instance !== null || d.component === null || d.component.status === Component.Loading)
                return;
            if (d.component.status === Component.Error) {
                d.status = "failed";
                console.warn(log, `${d.where()} failed: ${d.component.errorString().trim()}`);
                return;
            }
            const obj = d.component.createObject(root, {
                settings: root.widget.settings,
                vertical: root.vertical,
                screenScope: root.screenScope
            });
            if (obj === null) {
                d.status = "failed";
                console.warn(log, `${d.where()} failed: createObject returned null`);
                return;
            }
            d.instance = obj;
            d.status = "active";
            console.debug(log, `${d.where()} active`);
        }
    }

    LoggingCategory {
        id: log
        name: "mao.modules.bar"
        defaultLogLevel: LoggingCategory.Info
    }

    Component.onCompleted: {
        d.component = Qt.createComponent(`file://${Quickshell.shellPath(root.widget.path)}`, Component.Asynchronous);
        if (d.component.status === Component.Loading)
            d.component.statusChanged.connect(d.finish);
        else
            d.finish();
    }

    Component.onDestruction: d.alive = false
}
