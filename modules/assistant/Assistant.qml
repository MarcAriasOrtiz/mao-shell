pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services.panels

// The assistant (COMPONENT_SPECS.md §27, P6-002): a "global" module that
// registers its conversation as the bar panel "assistant", opened by its
// widget, the global shortcut mao-shell:assistant or IPC. Without a widget it
// grows from the middle of the right bar.
Scope {
    id: root

    Component.onCompleted: PanelService.registerPanel("assistant", panel, "right", "center")
    Component.onDestruction: PanelService.unregisterPanel("assistant")

    Component {
        id: panel

        AssistantPanel {
            // The panel host hands its focus on only to an item that asks for it.
            focus: true
        }
    }
}
