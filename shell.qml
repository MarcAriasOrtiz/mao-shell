import QtQuick
import Quickshell
import qs.core

// mao-shell entry point.
//
// Startup order: shared services (services/) are singletons created on first
// use; feature modules (modules/) are then loaded one by one through
// ModuleLoader, so a failing module does not stop the shell.
ShellRoot {
    id: root

    // Feature modules to load, in order: { name, path }, with paths relative to
    // the shell directory (for example "modules/bar/Bar.qml"). Empty until the
    // first module exists; later this list comes from the config service.
    readonly property var modules: []

    LoggingCategory {
        id: log
        name: "mao.shell"
        defaultLogLevel: LoggingCategory.Info
    }

    Instantiator {
        model: root.modules

        delegate: ModuleLoader {
            required property var modelData

            name: modelData.name
            path: modelData.path
        }
    }

    Component.onCompleted: console.info(log, `started, ${root.modules.length} module(s) configured`)
}
