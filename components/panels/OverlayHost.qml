import Quickshell
import QtQuick
import qs.services.panels

// Full-screen overlay with scrim (launcher, power menu). It registers `name`
// as a surface and is opened through PanelService; the window and `content`
// exist only while it is open. The content fills the monitor and must accept
// clicks on what it draws, since clicks elsewhere close the overlay.
// Its layer is "mao-shell-scrim" by default: Hyprland blurs the whole screen
// behind it (layer rule, docs/HYPRLAND_INTEGRATION.md); `layerNamespace`
// changes it ("mao-shell-overlay" blurs only what is nearly opaque).
Scope {
    id: root

    required property string name
    default property Component content: null
    property string layerNamespace: "mao-shell-scrim"
    // Blur the whole screen behind it (the "mao-shell-scrim" layer), and how
    // dark the screen behind gets (0..1; below 0, the theme's overlay).
    property bool blurBehind: true
    property real dim: -1

    readonly property bool open: PanelService.activeName === root.name && PanelService.mode === "pinned"

    SurfaceLoader {
        open: root.open
        screenName: root.open ? PanelService.activeScreen : ""
        scrim: true
        layerNamespace: root.blurBehind ? root.layerNamespace : "mao-shell-overlay"
        dim: root.dim
        content: root.content
        onDismissed: PanelService.close(root.name)
    }

    Component.onCompleted: PanelService.registerSurface(root.name)
    Component.onDestruction: PanelService.unregisterSurface(root.name)
}
