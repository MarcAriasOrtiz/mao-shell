import Quickshell
import QtQuick
import qs.components.panels

// Application launcher (COMPONENT_SPECS.md §19.1, §19.2): a "global" module
// that opens as the surface "launcher" on the focused monitor, through
// PanelService, IPC or the global shortcut mao-shell:launcher.
Scope {
    OverlayHost {
        name: "launcher"

        Component {
            LauncherView {}
        }
    }
}
