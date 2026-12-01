pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.services.panels
import "shortcutLogic.js" as Shortcuts

// Quickshell.Hyprland's type information references a base type it does not
// ship (PostReloadHook); the linter's import warning for it is suppressed in
// this file only.
// qmllint disable import

// Hyprland-specific integration, kept in one service (AGENTS.md §9). For now:
//   - focusedScreen: name of the focused monitor, "" when unknown;
//   - global shortcuts (shortcutLogic.js), registered with Hyprland's global
//     shortcuts protocol under appid "mao-shell" and bound by the user.
// Without Hyprland (HYPRLAND_INSTANCE_SIGNATURE unset, for example headless
// tests) the status is "unavailable" and nothing is registered.
Singleton {
    id: root

    readonly property bool available: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
    readonly property string status: root.available ? "ready" : "unavailable"
    readonly property string errorString: ""

    readonly property string focusedScreen: root.available ? (Hyprland.focusedMonitor?.name ?? "") : ""

    // Valid shortcuts; invalid entries are logged and skipped.
    readonly property var shortcuts: Shortcuts.SHORTCUTS.filter(entry => {
        const error = Shortcuts.validate(entry);
        if (error !== "")
            console.warn(log, error);
        return error === "";
    })

    function run(entry) {
        console.debug(log, `shortcut ${Shortcuts.qualifiedName(entry)} on "${root.focusedScreen}"`);
        if (entry.action === "togglePanel")
            PanelService.toggle(entry.panel, root.focusedScreen);
        else if (entry.action === "closePanel")
            PanelService.close("");
    }

    LoggingCategory {
        id: log
        name: "mao.services.hyprland"
        defaultLogLevel: LoggingCategory.Info
    }

    // The type information shipped for GlobalShortcut misses its base type
    // (PostReloadHook), so the linter cannot resolve it; it works at runtime.
    // qmllint disable unresolved-type required
    Instantiator {
        model: root.available ? root.shortcuts : []

        delegate: GlobalShortcut {
            required property var modelData

            appid: Shortcuts.APP_ID
            name: modelData.name
            description: modelData.description
            onPressed: root.run(modelData)
        }
    }
    // qmllint enable unresolved-type required

    Component.onCompleted: console.info(log, root.available ? `ready, ${root.shortcuts.length} global shortcut(s)` : "unavailable (not running under Hyprland)")
}
