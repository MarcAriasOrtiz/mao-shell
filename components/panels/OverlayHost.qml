import Quickshell
import QtQuick
import qs.services.panels

// Full-screen overlay with scrim (launcher, power menu). It registers `name`
// as a surface and is opened through PanelService; the window and `content`
// exist only while it is open. The content fills the monitor and must accept
// clicks on what it draws, since clicks elsewhere close the overlay.
Scope {
    id: root

    required property string name
    default property Component content: null

    readonly property bool open: PanelService.activeName === root.name && PanelService.mode === "pinned"

    SurfaceLoader {
        open: root.open
        screenName: root.open ? PanelService.activeScreen : ""
        scrim: true
        content: root.content
        onDismissed: PanelService.close(root.name)
    }

    Component.onCompleted: PanelService.registerSurface(root.name)
    Component.onDestruction: PanelService.unregisterSurface(root.name)
}
