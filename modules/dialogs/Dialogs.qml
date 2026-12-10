import Quickshell
import QtQuick
import qs.components.panels
import qs.services.panels

// Confirmation dialogs asked while no surface or module panel is open
// (PanelService.confirm). Those show their own: SurfaceWindow, DashboardPanel.
Scope {
    SurfaceLoader {
        open: PanelService.dialog !== null && !PanelService.dialogInPanel
        screenName: PanelService.dialog?.screen ?? ""
        scrim: true
        onDismissed: PanelService.back()
    }
}
