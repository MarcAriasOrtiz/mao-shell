pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.panels
import qs.services.panels
import qs.services.wallpaper

// Wallpaper selector (COMPONENT_SPECS.md §20): a "global" module that opens
// as the surface "wallpapers" on the focused monitor, through PanelService,
// IPC (`qs ipc call panels toggle wallpapers ""`), the launcher or the global
// shortcut mao-shell:wallpapers. The folder is scanned again each time it
// opens (WallpaperService.refresh); it closes once awww shows the chosen image.
Scope {
    OverlayHost {
        name: "wallpapers"
        // The desktop behind stays sharp: only the carousel is blurred.
        layerNamespace: "mao-shell-overlay"

        Component {
            WallpaperView {
                Component.onCompleted: {
                    WallpaperService.refresh();
                    EngineService.refresh();
                }
                onDone: PanelService.close("wallpapers")
            }
        }
    }
}
