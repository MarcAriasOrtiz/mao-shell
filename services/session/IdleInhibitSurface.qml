import Quickshell
import Quickshell.Wayland
import QtQuick

// The surface IdleInhibitService's inhibitor holds (P5-008): a transparent
// 1×1 background layer window that takes no input and reserves no space.
// In a file of its own, loaded only with Wayland: PanelWindow cannot even be
// compiled without its backend (headless).
// Quickshell creates PanelWindow at runtime; the linter wrongly reports it as uncreatable.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: surface

    readonly property bool inhibiting: inhibitor.enabled && surface.visible

    implicitWidth: 1
    implicitHeight: 1
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "mao-shell-idle-inhibit"
    mask: Region {}

    IdleInhibitor {
        id: inhibitor

        window: surface
        enabled: true
    }
}
