import QtQuick
import Quickshell
import Quickshell.Io

// Loads one feature module from its QML file and isolates its failures.
//
// The module file is compiled at runtime, so a broken module is reported here
// and in the log instead of preventing the whole shell from loading. A module's
// root object should be non-visual (Scope, or windows created inside it).
Scope {
    id: root

    // Identifier used in logs and diagnostics, for example "bar".
    required property string name
    // Path of the module's root QML file, relative to the shell directory,
    // for example "modules/bar/Bar.qml".
    required property string path

    // "loading", "active" or "failed".
    readonly property string status: d.status
    readonly property string errorString: d.errorString
    readonly property QtObject instance: d.instance

    QtObject {
        id: d

        property string status: "loading"
        property string errorString: ""
        property QtObject instance: null
        property bool alive: true

        function fail(reason) {
            d.status = "failed";
            d.errorString = reason;
            console.warn(log, `module "${root.name}" failed: ${reason}`);
        }

        function finish(component) {
            // The loader may be destroyed (for example by a reload) while the
            // component is still compiling.
            if (!d.alive)
                return;
            if (component.status === Component.Error) {
                d.fail(component.errorString().trim());
                return;
            }
            const obj = component.createObject(root);
            if (obj === null) {
                d.fail("createObject returned null");
                return;
            }
            d.instance = obj;
            d.status = "active";
            console.info(log, `module "${root.name}" active`);
        }
    }

    // Quickshell only hot-reloads files it finds through imports. Module files
    // are compiled at runtime, so watch the module's root file and request the
    // reload ourselves, following the global watchFiles setting.
    FileView {
        path: Quickshell.shellPath(root.path)
        watchChanges: Quickshell.watchFiles
        printErrors: false
        onFileChanged: {
            console.info(log, `module "${root.name}" changed, reloading`);
            Quickshell.reload(false);
        }
    }

    LoggingCategory {
        id: log
        name: "mao.core.modules"
        defaultLogLevel: LoggingCategory.Info
    }

    Component.onCompleted: {
        const url = Qt.resolvedUrl(`../${root.path}`);
        console.debug(log, `loading module "${root.name}" from ${url}`);
        const component = Qt.createComponent(url, Component.Asynchronous);
        if (component.status === Component.Loading)
            component.statusChanged.connect(() => d.finish(component));
        else
            d.finish(component);
    }

    Component.onDestruction: d.alive = false
}
