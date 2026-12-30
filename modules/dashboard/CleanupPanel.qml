pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.panels
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.theme

// The cleanup as a panel of its own (P7-001), opened by the bar widget: the
// same view as the dashboard's subpanel, as tall as the monitor allows and
// scrolled past that. It shows its confirmation itself and stays open, so the
// map can be seen while it cleans. Opened by hovering, the first press inside
// keeps it open.
FocusScope {
    id: root

    readonly property var screen: Quickshell.screens.find(s => s.name === PanelService.activeScreen) ?? null
    // Room inside the bars, less the panel's padding and a margin.
    readonly property real room: (root.screen?.height ?? 800) - ThemeService.barThicknessTop - ThemeService.barThickness - 4 * ThemeService.spacingLg

    implicitWidth: Math.round(ThemeService.textSize * 27)
    implicitHeight: Math.min(root.room, view.y + view.implicitHeight)

    // Above the content, so it sees every press; it never takes one.
    Item {
        anchors.fill: parent
        z: 1

        PointHandler {
            onActiveChanged: {
                if (active && PanelService.activeName === "cleanup" && PanelService.mode === "hover")
                    PanelService.open("cleanup", PanelService.activeScreen, "pinned");
            }
        }
    }

    TextLabel {
        id: title

        width: parent.width
        size: "xl"
        heading: true
        text: TranslationService.tr("cleanup.title")
    }

    CleanupView {
        id: view

        y: title.height + ThemeService.spacingMd
        width: parent.width
        height: root.implicitHeight - y
    }

    Loader {
        anchors.fill: parent
        anchors.margins: -ThemeService.spacingLg
        z: 100
        active: PanelService.activeName === "cleanup" && PanelService.dialog !== null

        sourceComponent: ConfirmDialog {
            dialog: PanelService.dialog
        }
    }
}
