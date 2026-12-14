pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.components.panels
import qs.services.clipboard
import qs.services.config
import qs.services.files
import qs.services.panels

// Application launcher (COMPONENT_SPECS.md §19.1, §19.2): a "global" module
// that opens as "launcher" on the focused monitor, through PanelService, IPC
// or the global shortcut mao-shell:launcher. Where it appears is
// `launcher.position` (P5-025): "center", a surface over the screen, or
// "bottom" / "left", a bar panel growing out of the middle of that bar.
//
// IPC: `qs ipc call launcher open <text>` opens it with that text already
// typed, for example "c " for the calculator or "f " for files.
Scope {
    id: root

    readonly property string position: ["bottom", "left"].includes(ConfigService.values.launcher?.position) ? ConfigService.values.launcher.position : "center"
    property string panelEdge: ""

    // One registration at a time: the old one goes before the new one comes.
    function sync() {
        if (root.panelEdge !== "" && root.panelEdge !== root.position) {
            PanelService.unregisterPanel("launcher");
            root.panelEdge = "";
        }
        if (root.position === "center") {
            overlay.active = true;
            return;
        }
        overlay.active = false;
        if (root.panelEdge === "") {
            PanelService.registerPanel("launcher", panel, root.position);
            root.panelEdge = root.position;
        }
    }

    onPositionChanged: root.sync()
    Component.onCompleted: root.sync()
    Component.onDestruction: {
        if (root.panelEdge !== "")
            PanelService.unregisterPanel("launcher");
    }

    Component {
        id: panel

        LauncherView {
            id: panelView

            inPanel: true
            Component.onCompleted: {
                const text = PanelService.takeLauncherText();
                if (text !== "")
                    panelView.setText(text);
            }
        }
    }

    OverlayHost {
        id: overlay

        name: "launcher"
        active: false
        blurBehind: ConfigService.values.launcher?.blur ?? false
        dim: (ConfigService.values.launcher?.dim ?? 60) / 100

        Component {
            LauncherView {
                id: view

                Component.onCompleted: {
                    const text = PanelService.takeLauncherText();
                    if (text !== "")
                        view.setText(text);
                }
            }
        }
    }

    // A file search still running is not needed once the launcher closes, nor
    // the clipboard preview.
    // (Not on the view's destruction: an old view can go after a new one
    // has started its search.)
    Connections {
        target: PanelService

        function onActiveNameChanged() {
            if (PanelService.activeName !== "launcher") {
                FileService.search("");
                ClipboardService.clearPreview();
            }
        }
    }

    IpcHandler {
        target: "launcher"

        function open(text: string): string {
            PanelService.openLauncher(text, "");
            return "ok";
        }
    }
}
