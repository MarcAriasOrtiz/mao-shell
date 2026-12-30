pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services.panels
import qs.services.config
import "../bar/widgets"
import "dashboardLogic.js" as Logic

// General Dashboard (COMPONENT_SPECS.md §21): a "global" module that registers
// the bar panel "dashboard" (PanelService.registerPanel). It grows out of the
// bar from the dashboard button, or from the middle of the right bar, opened
// by the button, the global shortcut "mao-shell:dashboard" or IPC
// (`qs ipc call panels open dashboard ""`). Its views are the pages of tiles
// (P5-026): General, Control (the Control Center, P4-017) and the user's own.
//
// A click on a block opens its detail as a subpanel: the same dashboards the
// bar indicators show.
Scope {
    id: root

    // One view per page (P5-026), each a GeneralView of its tiles. Rebuilt
    // only when a page is added, removed, moved, renamed or gets another
    // icon: the key is a string, so tile changes do not recreate the views.
    readonly property string pagesKey: JSON.stringify(Logic.normalizePages(ConfigService.values.dashboard?.pages).map(p => {
        const title = Logic.pageTitle(p);
        return [p.id, Logic.pageIcon(p), title.text !== "" ? title.text : TranslationService.tr(title.key)];
    }))
    readonly property var views: JSON.parse(root.pagesKey).map(([id, icon, text]) => ({
        name: id, icon: icon, text: text, component: page, page: id
    }))
    readonly property var subpanels: ({
        weather: { title: TranslationService.tr("weather.title"), component: weather },
        performance: { title: TranslationService.tr("performance.title"), component: performance },
        network: { title: TranslationService.tr("network.title"), component: network },
        audio: { title: TranslationService.tr("control.audio"), component: audio },
        bluetooth: { title: TranslationService.tr("bluetooth.title"), component: bluetooth },
        files: { title: TranslationService.tr("files.title"), component: files },
        media: { title: TranslationService.tr("dashboard.tile.media"), component: media },
        notifications: { title: TranslationService.tr("notifications.title"), component: notifications },
        updates: { title: TranslationService.tr("settings.widget.updates"), component: updates },
        wellbeing: { title: TranslationService.tr("wellbeing.title"), component: wellbeing },
        cleanup: { title: TranslationService.tr("cleanup.title"), component: cleanup }
    })

    Component.onCompleted: {
        PanelService.registerPanel("dashboard", panel, "right", "center");
        // Opened by its bar widget (P7-001).
        PanelService.registerPanel("cleanup", cleanupPanel, "right", "center");
    }
    Component.onDestruction: {
        PanelService.unregisterPanel("dashboard");
        PanelService.unregisterPanel("cleanup");
    }

    Component {
        id: cleanupPanel

        CleanupPanel {}
    }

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
        id: page

        GeneralView {}
    }

    Component {
        id: audio

        AudioDashboard {}
    }

    Component {
        id: wellbeing

        WellbeingCard {
            periods: true
        }
    }

    Component {
        id: cleanup

        CleanupView {}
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
