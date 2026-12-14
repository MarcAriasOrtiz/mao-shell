import Quickshell
import QtQuick

// Keeps a SurfaceWindow only while it is open, plus its closing animation.
// When its monitor is removed the window goes at once.
//
// Properties: open, screenName, scrim, layerNamespace and content (Component,
// filling the monitor). Signal dismissed(): Hyprland took the focus away.
Scope {
    id: root

    property bool open: false
    property string screenName: ""
    property bool scrim: false
    property string layerNamespace: "mao-shell-overlay"
    // How dark the scrim is (0..1); below 0, the theme's overlay colour.
    property real dim: -1
    property Component content: null

    signal dismissed()

    // Kept while the window closes, when the owner no longer names a monitor.
    property string shownName: ""
    property bool shown: false
    readonly property ShellScreen shownScreen: Quickshell.screens.find(s => s.name === root.shownName) ?? null

    function update() {
        if (!root.open)
            return;
        root.shownName = root.screenName;
        root.shown = true;
    }

    function adopt(window) {
        window.host = root;
    }

    onOpenChanged: root.update()
    onScreenNameChanged: root.update()
    onShownScreenChanged: {
        if (root.shownScreen === null && !root.open)
            root.shown = false;
    }
    Component.onCompleted: root.update()

    // Loaded by URL, so modules that use it also load without Wayland layer
    // surfaces (headless tests), and nothing is compiled until first opened.
    LazyLoader {
        id: loader

        active: root.shown && root.shownScreen !== null
        source: Qt.resolvedUrl("SurfaceWindow.qml")
        onItemChanged: {
            if (loader.item !== null)
                root.adopt(loader.item);
        }
    }
}
