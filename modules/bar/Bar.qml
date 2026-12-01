import Quickshell
import QtQuick

// Perimeter bars for one monitor (COMPONENT_SPECS.md §5.1, §5.3, §5.5).
//
// A "screen" module: one instance per monitor, with that monitor's ScreenScope
// injected. The four bars are drawn by a single full-screen frame surface
// (BarFrame) so they form one continuous shape with rounded inner corners.
// Space is reserved by four invisible surfaces (BarExclusion), one per edge,
// because the frame itself must not reserve the whole screen.
Scope {
    id: root

    required property var screenScope

    BarFrame {
        screenScope: root.screenScope
    }

    BarExclusion {
        screenScope: root.screenScope
        edge: "top"
    }

    BarExclusion {
        screenScope: root.screenScope
        edge: "bottom"
    }

    BarExclusion {
        screenScope: root.screenScope
        edge: "left"
    }

    BarExclusion {
        screenScope: root.screenScope
        edge: "right"
    }
}
