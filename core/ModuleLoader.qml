import Quickshell
import Quickshell.Io
import QtQuick

// Loads one feature module from its QML file and isolates its failures.
//
// The module file is compiled at runtime, so a broken module is reported here
// and in the log instead of preventing the whole shell from loading. A module's
// root object should be non-visual (Scope, or windows created inside it).
// Setting `active` to false destroys the instance; setting it back creates a
// new one from the already compiled component.
Scope {
    id: root

    // Identifier used in logs and diagnostics, for example "bar" or
    // "bar@HDMI-A-1" for a per-monitor instance.
    required property string name
    // Path of the module's root QML file, relative to the shell directory,
    // for example "modules/bar/Bar.qml".
    required property string path
    // Whether the module should be running.
    property bool active: true
    // Initial properties for the module's root object, for example
    // { screenScope: scope } for a per-monitor module.
    property var initialProperties: ({})

    // "loading", "active", "disabled" or "failed".
    readonly property string status: d.status
    readonly property string errorString: d.errorString
    readonly property QtObject instance: d.instance

    QtObject {
        id: d

        property string status: "loading"
        property string errorString: ""
        property QtObject instance: null
        property var component: null
        property bool alive: true

        function fail(reason) {
            d.status = "failed";
            d.errorString = reason;
            console.warn(log, `module "${root.name}" failed: ${reason}`);
        }

        // Creates the instance when the module should run and the component
        // is ready. Called on start, on compilation and when re-activated.
        function instantiate() {
            // The loader may be destroyed (for example by a reload) while the
            // component is still compiling.
            if (!d.alive || !root.active || d.instance !== null || d.component === null)
                return;
            if (d.component.status === Component.Loading) {
                d.status = "loading";
                return;
            }
            if (d.component.status === Component.Error) {
                d.fail(d.component.errorString().trim());
                return;
            }
            const obj = d.component.createObject(root, root.initialProperties);
            if (obj === null) {
                d.fail("createObject returned null");
                return;
            }
            d.instance = obj;
            d.status = "active";
            d.errorString = "";
            console.info(log, `module "${root.name}" active`);
        }

        function release() {
            if (d.instance !== null) {
                d.instance.destroy();
                d.instance = null;
                console.info(log, `module "${root.name}" disabled`);
            }
            d.status = "disabled";
            d.errorString = "";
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

    onActiveChanged: root.active ? d.instantiate() : d.release()

    Component.onCompleted: {
        // A file URL, not the qs: scheme: Quickshell's qs: tree only contains
        // files reached through imports from shell.qml, so files next to a
        // runtime-loaded module (its own components) would not resolve there.
        const url = `file://${Quickshell.shellPath(root.path)}`;
        console.debug(log, `loading module "${root.name}" from ${url}`);
        d.component = Qt.createComponent(url, Component.Asynchronous);
        if (d.component.status === Component.Loading)
            d.component.statusChanged.connect(d.instantiate);
        if (root.active)
            d.instantiate();
        else
            d.release();
    }

    Component.onDestruction: d.alive = false
}
