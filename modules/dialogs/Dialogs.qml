import Quickshell
import QtQuick
import qs.components.panels
import qs.services.panels

// Confirmation dialogs asked while no surface is open (PanelService.confirm).
// An open surface shows its own, see SurfaceWindow.
Scope {
    SurfaceLoader {
        open: PanelService.dialog !== null && !PanelService.surfaceOpen
        screenName: PanelService.dialog?.screen ?? ""
        scrim: true
        onDismissed: PanelService.back()
    }
}
