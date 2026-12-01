import Quickshell
import QtQuick

// Test module for module hosting (P2-001). Works as a "global" module and as a
// "screen" module: it logs when it starts and stops, and which screen it got.
// Loaded only as the development module, for example
//   MAO_SHELL_DEV_MODULE=tests/modules/ProbeModule.qml MAO_SHELL_DEV_MODULE_KIND=screen
Scope {
    id: root

    // Injected for "screen" modules; null for a "global" module.
    property var screenScope: null

    LoggingCategory {
        id: log
        name: "mao.tests.probe"
        defaultLogLevel: LoggingCategory.Info
    }

    Component.onCompleted: console.info(log, `probe started${root.screenScope ? ` on "${root.screenScope.name}"` : ""}`)
    Component.onDestruction: console.info(log, "probe stopped")
}
