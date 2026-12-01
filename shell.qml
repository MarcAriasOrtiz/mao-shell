import QtQuick
import Quickshell
import qs.components.panels
import qs.components.text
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
    readonly property var modules: root.devModule !== "" ? [{ name: "dev", path: root.devModule }] : []

    // Development only: scripts/run-nested.sh --dev-module sets
    // MAO_SHELL_DEV_MODULE to a QML file inside the repository (for example a
    // visual check under tests/visual/), which is loaded as one extra module.
    // Anything that is not a relative .qml path without ".." is ignored.
    readonly property string devModule: {
        const path = Quickshell.env("MAO_SHELL_DEV_MODULE") || "";
        if (path === "")
            return "";
        if (!/^[A-Za-z0-9_][A-Za-z0-9_./-]*\.qml$/.test(path) || path.split("/").includes("..")) {
            console.warn(log, `ignoring MAO_SHELL_DEV_MODULE "${path}": not a relative .qml path inside the shell directory`);
            return "";
        }
        return path;
    }

    // Referencing the services here creates them before any module is loaded.
    readonly property string configStatus: ConfigService.status
    readonly property string themeStatus: ThemeService.status

    LoggingCategory {
        id: log
        name: "mao.shell"
        defaultLogLevel: LoggingCategory.Info
    }

    // One scope per connected monitor, following hotplug and geometry changes.
    ScreenScopes {}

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
