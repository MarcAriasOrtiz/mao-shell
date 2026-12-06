import Quickshell
import QtQuick
import qs.components.panels
import qs.services.config
import "../bar/widgets"
import "../control-center"

// General Dashboard (COMPONENT_SPECS.md §21): a "global" module that opens as
// the lateral panel "dashboard" from the right bar's button, the global
// shortcut "mao-shell:dashboard" or IPC (`qs ipc call panels open dashboard ""`).
// The Control Center (P4-017) is its second view.
//
// A click on a block opens its detail as a subpanel: the same dashboards the
// bar indicators show.
Scope {
    LateralPanel {
        name: "dashboard"
        views: [
            { name: "general", icon: "dashboard", text: TranslationService.tr("dashboard.general"), component: general },
            { name: "control", icon: "settings", text: TranslationService.tr("control.title"), component: control }
        ]
        subpanels: ({
            weather: { title: TranslationService.tr("weather.title"), component: weather },
            performance: { title: TranslationService.tr("performance.title"), component: performance },
            network: { title: TranslationService.tr("network.title"), component: network },
            audio: { title: TranslationService.tr("control.audio"), component: audio },
            bluetooth: { title: TranslationService.tr("bluetooth.title"), component: bluetooth },
            files: { title: TranslationService.tr("files.title"), component: files }
        })
    }

    Component {
        id: files

        FilesView {}
    }

    Component {
        id: general

        GeneralView {}
    }

    Component {
        id: control

        ControlView {}
    }

    Component {
        id: audio

        AudioDashboard {}
    }

    Component {
        id: weather

        WeatherCard {}
    }

    Component {
        id: performance

        PerformanceDashboard {}
    }

    Component {
        id: network

        NetworkDashboard {}
    }

    Component {
        id: bluetooth

        BluetoothDashboard {}
    }
}
