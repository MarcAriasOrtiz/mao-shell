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
// `launcher.position` (P5-025): "center", a surface over the screen, or a bar
// ("top", "bottom", "left", "right"): a bar panel growing out of it, at
// `launcher.align` ("start", left or top; "center"; "end").
//
// IPC: `qs ipc call launcher open <text>` opens it with that text already
// typed, for example "c " for the calculator or "f " for files.
Scope {
    id: root

    readonly property string position: ["top", "bottom", "left", "right"].includes(ConfigService.values.launcher?.position) ? ConfigService.values.launcher.position : "center"
    readonly property string align: ["start", "end"].includes(ConfigService.values.launcher?.align) ? ConfigService.values.launcher.align : "center"
    readonly property string placement: root.position === "center" ? "" : `${root.position}:${root.align}`
    // Where the bar panel is registered ("edge:align"), or "".
    property string registered: ""

    // One registration at a time: the old one goes before the new one comes.
    function sync() {
        if (root.registered !== "" && root.registered !== root.placement) {
            PanelService.unregisterPanel("launcher");
            root.registered = "";
        }
        if (root.placement === "") {
            overlay.active = true;
            return;
        }
        overlay.active = false;
        if (root.registered === "") {
            PanelService.registerPanel("launcher", panel, root.position, root.align);
            root.registered = root.placement;
        }
    }

    onPlacementChanged: root.sync()
    Component.onCompleted: root.sync()
    Component.onDestruction: {
        if (root.registered !== "")
            PanelService.unregisterPanel("launcher");
    }

    Component {
        id: panel

        LauncherView {
            id: panelView

            // The panel host's Loader hands its focus on only to an item that
            // asks for it: without this the search field gets no keys.
            focus: true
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
