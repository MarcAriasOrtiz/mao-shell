import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components.controls
import qs.services.config
import qs.services.theme

// The settings window (COMPONENT_SPECS.md §34.2; decided 2026-12-04): a normal
// Hyprland window, so it can be tiled, floated, moved and left open. A
// "global" module: one window, shown while SettingsService.isOpen. Closing it
// from the compositor closes it here too. Opening it again while it is open
// brings the same window to the front.
Scope {
    id: root

    FloatingWindow {
        id: window

        title: TranslationService.tr("settings.windowTitle")
        implicitWidth: Math.round(960 * ThemeService.uiScale)
        implicitHeight: Math.round(660 * ThemeService.uiScale)
        minimumSize: Qt.size(Math.round(640 * ThemeService.uiScale), Math.round(420 * ThemeService.uiScale))
        color: ThemeService.surface
        visible: false

        onVisibleChanged: {
            if (!window.visible && SettingsService.isOpen)
                SettingsService.close();
        }

        SettingsView {
            anchors.fill: parent
            focus: true
        }

        FocusWatch {}
    }

    Connections {
        target: SettingsService

        function onIsOpenChanged() {
            window.visible = SettingsService.isOpen;
        }

        // The foreign toplevel list has our window too; activating it asks
        // the compositor to focus it.
        function onRaiseRequested() {
            ToplevelManager.toplevels.values.find(t => t.title === window.title)?.activate();
        }
    }

    Component.onCompleted: window.visible = SettingsService.isOpen
}
