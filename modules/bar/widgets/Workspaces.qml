pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import "wheelLogic.js" as Wheel

// Workspaces widget (COMPONENT_SPECS.md §9.4): the workspaces of this bar's
// monitor as rounded segments, from HyprlandService. A click switches to the
// workspace (or toggles a special workspace) through the service.
//
// States are told apart by shape and weight, not by colour alone:
//   active   - longer segment, 2 px primary outline, bold label;
//   occupied - filled segment, normal label;
//   empty    - smaller, outline only, muted label;
//   special  - square-cornered segment labelled with the special name, after
//              the numbered ones;
//   urgent   - error-coloured outline.
//
// Settings:
//   minimum - numbered slots shown at least (default 5, 0..20); empty slots
//             let you switch to a workspace that does not exist yet;
//   scroll  - the mouse wheel switches to the next or previous numbered
//             workspace (default true).
Grid {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    readonly property int minimum: Math.max(0, Math.min(20, Math.round(root.settings?.minimum ?? 5)))
    readonly property var entries: HyprlandService.workspacesFor(root.screenScope?.name ?? "", root.minimum)
    readonly property int segment: ThemeService.textSize + ThemeService.spacingSm * 2

    rows: root.vertical ? -1 : 1
    columns: root.vertical ? 1 : -1
    spacing: ThemeService.spacingSm
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter
    visible: HyprlandService.available

    Accessible.role: Accessible.List
    Accessible.name: TranslationService.tr("workspaces.label")

    WheelHandler {
        id: wheelInput

        property real rest: 0

        enabled: root.settings?.scroll ?? true
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const n = Wheel.notches(wheelInput.rest, Wheel.delta(event.angleDelta.x, event.angleDelta.y));
            wheelInput.rest = n.rest;
            // Down (towards the user) goes to the next workspace.
            if (n.steps !== 0)
                HyprlandService.focusNeighbour(root.entries, -n.steps);
        }
    }

    Repeater {
        // Keyed by workspace, so a state change updates a segment in place
        // (and animates it) instead of recreating it.
        model: ScriptModel {
            values: root.entries.map(e => e.key)
        }

        delegate: Rectangle {
            id: segment

            required property string modelData
            readonly property var entry: root.entries.find(e => e.key === segment.modelData) ?? null
            readonly property bool active: segment.entry?.active ?? false
            readonly property bool occupied: segment.entry?.occupied ?? false
            readonly property bool special: segment.entry?.special ?? false
            readonly property bool empty: !segment.active && !segment.occupied && !segment.special
            // Thickness across the bar: empty segments are smaller.
            readonly property real across: segment.empty ? Math.round(root.segment * 0.75) : root.segment
            // Length along the bar.
            readonly property real along: segment.active ? root.segment * 2
                : segment.special && !root.vertical ? Math.max(root.segment, label.implicitWidth + ThemeService.spacing * 2)
                : segment.across

            width: root.vertical ? segment.across : segment.along
            height: root.vertical ? segment.along : segment.across
            radius: segment.special ? ThemeService.radiusSm : Math.min(segment.width, segment.height) / 2
            color: hover.hovered ? ThemeService.surfaceHovered
                : segment.occupied || segment.active ? ThemeService.surfaceElevated : "transparent"
            border.width: segment.active ? 2 : 1
            border.color: segment.entry?.urgent ? ThemeService.error
                : segment.active ? ThemeService.primary : ThemeService.border

            Accessible.role: Accessible.Button
            Accessible.name: TranslationService.tr(segment.active ? "workspaces.active" : segment.occupied ? "workspaces.occupied" : "workspaces.empty", { name: segment.entry?.label ?? "" })
            Accessible.onPressAction: HyprlandService.focusWorkspace(segment.entry)

            scale: tap.pressed ? 0.85 : 1

            Behavior on scale {
                enabled: root.visible

                ElasticAnimation {
                    speed: "fast"
                }
            }
            Behavior on width {
                MoveAnimation { speed: "fast" }
            }
            Behavior on height {
                MoveAnimation { speed: "fast" }
            }
            Behavior on color {
                ColorFade {}
            }

            TextLabel {
                id: label

                anchors.centerIn: parent
                size: "sm"
                mono: !segment.special
                tone: segment.occupied || segment.active ? "normal" : "muted"
                font.bold: segment.active
                // A vertical bar has no room for a special workspace's name.
                text: segment.special && root.vertical ? (segment.entry?.label ?? "").slice(0, 1) : (segment.entry?.label ?? "")
            }

            HoverHandler {
                id: hover

                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                id: tap

                gesturePolicy: TapHandler.ReleaseWithinBounds
                onTapped: HyprlandService.focusWorkspace(segment.entry)
            }
        }
    }
}
