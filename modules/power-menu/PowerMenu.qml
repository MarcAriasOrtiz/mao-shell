import Quickshell
import QtQuick
import qs.components.panels
import qs.services.panels
import qs.services.session

// Power menu (COMPONENT_SPECS.md §18): a "global" module that opens as the
// surface "power-menu". It closes when the system accepts an action.
Scope {
    OverlayHost {
        name: "power-menu"

        Component {
            PowerMenuView {}
        }
    }

    Connections {
        target: SessionService

        function onDone() {
            PanelService.close("power-menu");
        }
    }
}
