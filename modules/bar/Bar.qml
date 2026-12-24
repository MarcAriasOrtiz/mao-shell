pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services.config
import qs.services.theme
import "barLogic.js" as BarLogic
import "../../core/widgetRegistry.js" as Widgets

// Perimeter bars for one monitor (COMPONENT_SPECS.md §5.1, §5.3, §5.5).
//
// A "screen" module: one instance per monitor, with that monitor's ScreenScope
// injected. The four bars are drawn by a single full-screen frame surface
// (BarFrame) so they form one continuous shape with rounded inner corners.
// Space is reserved by four invisible surfaces (BarExclusion), one per edge,
// because the frame itself must not reserve the whole screen.
//
// Widgets come from the configuration (`bars.<edge>.widgets`, validated by
// core/widgetRegistry.js), so every monitor shows the same distribution and changes
// apply live. Development only: MAO_SHELL_DEV_WIDGET adds the widget type
// "dev" from a QML file inside the repository.
Scope {
    id: root

    required property var screenScope

    readonly property var registry: Widgets.buildRegistry(Widgets.WIDGETS, Widgets.devWidget(Quickshell.env("MAO_SHELL_DEV_WIDGET") || ""))
    readonly property var distribution: Widgets.normalize(ConfigService.values.bars ?? {}, root.registry)

    // Visibility mode per edge, validated; errors are reported with the
    // distribution errors.
    readonly property var visibility: {
        const modes = {};
        const errors = [];
        for (const edge of ["top", "bottom", "left", "right"]) {
            const checked = BarLogic.visibilityMode(ConfigService.values.bars?.[edge]?.visibility);
            modes[edge] = checked.mode;
            if (checked.error !== "")
                errors.push(`bars.${edge}.visibility: ${checked.error}`);
        }
        return { modes: modes, errors: errors };
    }

    LoggingCategory {
        id: log
        name: "mao.modules.bar"
        defaultLogLevel: LoggingCategory.Info
    }

    // Distribution errors are logged when they change, not on every
    // configuration change.
    property string reportedErrors: ""

    function report(errors) {
        for (const error of errors)
            console.warn(log, `${root.screenScope?.name ?? ""}: ${error}`);
    }

    function reportDistribution() {
        const errors = root.distribution.errors.concat(root.visibility.errors);
        const key = JSON.stringify(errors);
        if (key === root.reportedErrors)
            return;
        root.reportedErrors = key;
        root.report(errors);
    }

    onDistributionChanged: root.reportDistribution()
    onVisibilityChanged: root.reportDistribution()
    Component.onCompleted: {
        root.report(root.registry.errors);
        root.reportDistribution();
    }

    // A layer's namespace is fixed once it is shown, so the frame is made
    // again when the visual profile's blur changes (it moves between
    // "mao-shell-frame" and "mao-shell-plain", P5-013).
    property bool frameShown: true

    Connections {
        target: ThemeService

        function onBlurEnabledChanged() {
            root.frameShown = false;
            Qt.callLater(() => root.frameShown = true);
        }
    }

    LazyLoader {
        active: root.frameShown

        BarFrame {
            screenScope: root.screenScope
            widgets: root.distribution.edges
            modes: root.visibility.modes
        }
    }

    BarExclusion {
        screenScope: root.screenScope
        edge: "top"
        mode: root.visibility.modes.top
    }

    BarExclusion {
        screenScope: root.screenScope
        edge: "bottom"
        mode: root.visibility.modes.bottom
    }

    BarExclusion {
        screenScope: root.screenScope
        edge: "left"
        mode: root.visibility.modes.left
    }

    BarExclusion {
        screenScope: root.screenScope
        edge: "right"
        mode: root.visibility.modes.right
    }
}
