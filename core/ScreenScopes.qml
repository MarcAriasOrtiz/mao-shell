pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

// Keeps one ScreenScope per connected monitor (Quickshell.screens). Monitors
// that are connected get a scope; disconnected ones have theirs destroyed.
// No monitor names or coordinates are assumed. Each scope hosts the enabled
// "screen" modules (see ScreenScope).
//
// IPC (diagnostics): `qs ipc call screens count` and `qs ipc call screens list`
// (JSON array of { name, x, y, width, height, devicePixelRatio }).
Scope {
    id: root

    // The live ScreenScope objects, one per monitor.
    readonly property list<QtObject> scopes: variants.instances

    // Registry entries of kind "screen" and the disabled names, passed to
    // every scope.
    property var modules: []
    property var disabledModules: []

    Variants {
        id: variants

        model: Quickshell.screens

        delegate: ScreenScope {
            modules: root.modules
            disabledModules: root.disabledModules
        }
    }

    IpcHandler {
        target: "screens"

        function count(): int {
            return root.scopes.length;
        }

        function list(): string {
            return JSON.stringify(root.scopes.map(scope => ({
                name: scope.name,
                x: scope.x,
                y: scope.y,
                width: scope.width,
                height: scope.height,
                devicePixelRatio: scope.devicePixelRatio
            })));
        }
    }
}
