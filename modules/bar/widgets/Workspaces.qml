pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import "wheelLogic.js" as Wheel
import "workspacesWidgetLogic.js" as Logic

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
// The active outline is one indicator that slides from the old workspace to
// the new one, stretching like a drop (its leading end arrives first), timed
// by Settings → Animations (ThemeService.workspaceDuration).
//
// Settings:
//   minimum - numbered slots shown at least (default 5, 0..20); empty slots
//             let you switch to a workspace that does not exist yet;
//   scroll  - the mouse wheel switches to the next or previous numbered
//             workspace (default true).
Item {
    id: root

    property var settings: ({})
    property bool vertical: false
    property var screenScope: null

    readonly property int minimum: Math.max(0, Math.min(20, Math.round(root.settings?.minimum ?? 5)))
    readonly property var entries: HyprlandService.workspacesFor(root.screenScope?.name ?? "", root.minimum)
    readonly property int segment: ThemeService.textSize + ThemeService.spacingSm * 2

    width: grid.implicitWidth
    height: grid.implicitHeight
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

    // The segments' final lengths along the bar, for the indicator.
    readonly property var lengths: {
        void repeater.count;
        // qmllint disable missing-property
        return root.entries.map((e, i) => repeater.itemAt(i)?.along ?? 0);
        // qmllint enable missing-property
    }
    readonly property int activeIndex: root.entries.findIndex(e => e.active)
    readonly property var activeSpan: Logic.span(root.lengths, grid.spacing, root.activeIndex)

    Grid {
        id: grid

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacingSm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Repeater {
            id: repeater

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
                // The active outline is the sliding indicator.
                border.width: segment.active && !segment.entry?.urgent ? 0 : 1
                border.color: segment.entry?.urgent ? ThemeService.error : ThemeService.border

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
                    NumberAnimation {
                        duration: ThemeService.workspaceDuration
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: ThemeService.workspaceDuration
                        easing.type: Easing.OutCubic
                    }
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

    // The active workspace's outline, sliding between segments.
    Rectangle {
        id: indicator

        property real lo: 0
        property real hi: 0
        property var shownSpan: null

        function moveTo(target) {
            if (target === null)
                return;
            if (indicator.shownSpan === null) {
                indicator.shownSpan = target;
                indicator.lo = target.lo;
                indicator.hi = target.hi;
                return;
            }
            const d = Logic.durations(indicator.shownSpan, target, root.visible ? ThemeService.workspaceDuration : 0);
            indicator.shownSpan = target;
            loAnimation.stop();
            hiAnimation.stop();
            loAnimation.duration = d.lo;
            loAnimation.to = target.lo;
            hiAnimation.duration = d.hi;
            hiAnimation.to = target.hi;
            loAnimation.start();
            hiAnimation.start();
        }

        visible: root.activeSpan !== null && !(root.entries[root.activeIndex]?.urgent ?? false)
        x: root.vertical ? (root.width - root.segment) / 2 : indicator.lo
        y: root.vertical ? indicator.lo : (root.height - root.segment) / 2
        width: root.vertical ? root.segment : Math.max(root.segment, indicator.hi - indicator.lo)
        height: root.vertical ? Math.max(root.segment, indicator.hi - indicator.lo) : root.segment
        radius: root.segment / 2
        color: "transparent"
        border.width: 2
        border.color: ThemeService.primary

        NumberAnimation {
            id: loAnimation

            target: indicator
            property: "lo"
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: hiAnimation

            target: indicator
            property: "hi"
            easing.type: Easing.OutCubic
        }
    }

    onActiveSpanChanged: indicator.moveTo(root.activeSpan)
}
