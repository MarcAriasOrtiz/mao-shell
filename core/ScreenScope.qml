import Quickshell
import QtQuick

// Shell scope for one monitor. ScreenScopes creates one per ShellScreen and
// destroys it when the monitor is removed. Per-monitor shell surfaces are
// created inside it and bind their `screen` to `screen`.
//
// Geometry is in logical pixels in the global layout, so it already reflects
// the monitor's scale (a 1920x1080 output at scale 1.5 is 1280x720).
// `devicePixelRatio` is Qt's integer output scale: Hyprland advertises the
// fractional scale rounded up (1.5 -> 2), and Qt applies the exact fractional
// scale to each window separately. The compositor's exact scale is
// compositor-specific and is not read here. All values follow the compositor
// live.
Scope {
    id: root

    // Set by Variants.
    required property ShellScreen modelData

    readonly property ShellScreen screen: root.modelData
    readonly property string name: root.modelData?.name ?? ""
    readonly property int x: root.modelData?.x ?? 0
    readonly property int y: root.modelData?.y ?? 0
    readonly property int width: root.modelData?.width ?? 0
    readonly property int height: root.modelData?.height ?? 0
    readonly property real devicePixelRatio: root.modelData?.devicePixelRatio ?? 1
    readonly property int orientation: root.modelData?.orientation ?? Qt.PrimaryOrientation

    function describe(): string {
        return `${root.width}x${root.height}+${root.x}+${root.y} dpr ${root.devicePixelRatio}`;
    }

    // The screen object is already gone when the scope is destroyed, so its
    // name is kept for the removal log line.
    property string loggedName: ""

    LoggingCategory {
        id: log
        name: "mao.core.screens"
        defaultLogLevel: LoggingCategory.Info
    }

    Connections {
        target: root.modelData

        function onGeometryChanged() {
            console.debug(log, `screen "${root.name}" geometry ${root.describe()}`);
        }

        function onPhysicalPixelDensityChanged() {
            console.debug(log, `screen "${root.name}" device pixel ratio ${root.devicePixelRatio}`);
        }

        function onOrientationChanged() {
            console.debug(log, `screen "${root.name}" orientation ${root.orientation}`);
        }
    }

    Component.onCompleted: {
        root.loggedName = root.name;
        console.info(log, `screen "${root.name}" added: ${root.describe()}`);
    }
    Component.onDestruction: console.info(log, `screen "${root.loggedName}" removed`)
}
