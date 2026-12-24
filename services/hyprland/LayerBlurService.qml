pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.core

// qmllint disable import

// The compositor's blur behind mao-shell's own surfaces: Hyprland only blurs
// a layer that a rule asks for, so mao-shell applies the rules for its own
// namespaces live (`hyprctl eval`), at start and after a configuration
// reload, never by editing the user's files. Which surface is blurred is
// decided by its namespace (Settings → Appearance → Blur moves the frame
// from "mao-shell-frame" to "mao-shell-plain", which has no rule), and how
// strong the blur is by Hyprland's own decoration:blur. Applying again only
// redefines the same rules; those a stopped shell leaves match nothing else.
//
//   status: "initializing", "ready" or "unavailable" (no usable hyprctl, or
//           not a Lua configuration).
Singleton {
    id: root

    property string status: "initializing"

    // Pixels with an alpha of `ignoreAlpha` or less are not blurred.
    readonly property var rules: [
        { namespace: "mao-shell-frame", ignoreAlpha: 0 },
        // The launcher's box, not its dimmed background.
        { namespace: "mao-shell-overlay", ignoreAlpha: 0.7 },
        { namespace: "mao-shell-panel", ignoreAlpha: 0 },
        { namespace: "mao-shell-scrim", ignoreAlpha: 0 }
    ]

    property bool again: false

    function apply() {
        if (runner.running)
            root.again = true;
        else if (!runner.run())
            root.status = "unavailable";
    }

    CommandRunner {
        id: runner

        label: "layer blur"
        command: ["hyprctl", "eval", `(function() ${root.rules.map(r => `hl.layer_rule({ name = "${r.namespace}-blur", match = { namespace = "${r.namespace}" }, blur = true, ignore_alpha = ${r.ignoreAlpha} })`).join(" ")} end)()`]
        timeoutMs: 5000

        onFinished: result => {
            const ok = result.outcome === "ok" && result.stdout.trim() === "ok";
            root.status = ok ? "ready" : "unavailable";
            if (ok)
                console.info(log, "blur rules applied");
            else
                console.warn(log, "the blur rules could not be applied");
            if (root.again) {
                root.again = false;
                root.apply();
            }
        }
    }

    Connections {
        target: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== "" ? Hyprland : null

        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.apply();
        }
    }

    Component.onCompleted: root.apply()

    LoggingCategory {
        id: log

        name: "mao.services.layerblur"
        defaultLogLevel: LoggingCategory.Info
    }
}
