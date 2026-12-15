import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.services.config
import qs.services.theme
import "barLogic.js" as Logic

// Invisible surface that reserves the space of one bar on one edge, so
// Hyprland keeps normal windows out of it. It draws nothing and takes no input;
// the bar itself is drawn by BarFrame.
// Quickshell creates PanelWindow at runtime; the linter wrongly reports it as uncreatable.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    required property var screenScope
    // "top", "bottom", "left" or "right".
    required property string edge
    // Validated visibility mode; only "always" bars reserve space.
    property string mode: "always"

    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property int thickness: root.edge === "top" ? ThemeService.barThicknessTop : ThemeService.barThickness

    screen: root.screenScope.screen
    anchors {
        top: root.edge === "top" || root.vertical
        bottom: root.edge === "bottom" || root.vertical
        left: root.edge === "left" || !root.vertical
        right: root.edge === "right" || !root.vertical
    }
    // The bar and the room it keeps for the windows (bars.windowGap, which
    // follows the interface scale).
    readonly property int reserved: Logic.reservedThickness(root.mode, root.thickness,
        Logic.windowGap(ConfigService.values.bars?.windowGap) * ThemeService.uiScale)

    implicitWidth: root.vertical ? Math.max(1, root.reserved) : 0
    implicitHeight: root.vertical ? 0 : Math.max(1, root.reserved)
    exclusiveZone: root.reserved
    color: "transparent"
    // An empty region: pointer input passes through to BarFrame.
    mask: Region {}

    WlrLayershell.namespace: `mao-shell-bar-${root.edge}`
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
}
