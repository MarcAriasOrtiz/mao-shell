import QtQuick
import Quickshell
import qs.core
import qs.services.config
import qs.services.theme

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

    // Referencing the services here creates them before any module is loaded.
    readonly property string configStatus: ConfigService.status
    readonly property string themeStatus: ThemeService.status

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

    Component.onCompleted: {
        console.debug(log, `config service ${root.configStatus}, theme service ${root.themeStatus}`);
        console.info(log, `started, ${root.modules.length} module(s) configured`);
    }
}
