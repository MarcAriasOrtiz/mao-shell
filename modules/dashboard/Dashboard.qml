pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services.panels
import qs.services.config
import "../bar/widgets"
import "../control-center"

// General Dashboard (COMPONENT_SPECS.md §21): a "global" module that registers
// the bar panel "dashboard" (PanelService.registerPanel). It grows out of the
// bar from the dashboard button, or from the middle of the right bar, opened
// by the button, the global shortcut "mao-shell:dashboard" or IPC
// (`qs ipc call panels open dashboard ""`). The Control Center (P4-017) is its
// second view.
//
// A click on a block opens its detail as a subpanel: the same dashboards the
// bar indicators show.
Scope {
    id: root

    readonly property var views: [
        { name: "general", icon: "dashboard", text: TranslationService.tr("dashboard.general"), component: general },
        { name: "control", icon: "settings", text: TranslationService.tr("control.title"), component: control }
    ]
    readonly property var subpanels: ({
        weather: { title: TranslationService.tr("weather.title"), component: weather },
        performance: { title: TranslationService.tr("performance.title"), component: performance },
        network: { title: TranslationService.tr("network.title"), component: network },
        audio: { title: TranslationService.tr("control.audio"), component: audio },
        bluetooth: { title: TranslationService.tr("bluetooth.title"), component: bluetooth },
        files: { title: TranslationService.tr("files.title"), component: files },
        media: { title: TranslationService.tr("dashboard.tile.media"), component: media },
        notifications: { title: TranslationService.tr("notifications.title"), component: notifications },
        updates: { title: TranslationService.tr("settings.widget.updates"), component: updates }
    })

    Component.onCompleted: PanelService.registerPanel("dashboard", panel, "right", "center")
    Component.onDestruction: PanelService.unregisterPanel("dashboard")

    Component {
        id: panel

        DashboardPanel {
            views: root.views
            subpanels: root.subpanels
        }
    }

    Component {
        id: notifications

        NotificationsPanel {}
    }

    Component {
        id: updates

        UpdatesDashboard {}
    }

    Component {
        id: media

        MediaDashboard {}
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
