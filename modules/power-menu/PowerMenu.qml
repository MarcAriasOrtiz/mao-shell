import Quickshell
import QtQuick
import qs.components.panels
import qs.services.config
import qs.services.panels
import qs.services.session

// Power menu (COMPONENT_SPECS.md §18): a "global" module that opens as the
// surface "power-menu". It closes when the system accepts an action.
Scope {
    OverlayHost {
        name: "power-menu"
        blurBehind: ConfigService.values.powerMenu?.blur ?? true
        dim: (ConfigService.values.powerMenu?.dim ?? 60) / 100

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
