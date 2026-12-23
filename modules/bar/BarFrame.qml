import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.components.controls
import qs.services.audio
import qs.services.config
import qs.components.motion
import qs.services.layout
import qs.services.panels
import qs.services.theme
import "barLogic.js" as Logic
import "waveLogic.js" as Wave

// The four perimeter bars of one monitor, drawn as one continuous frame with
// rounded inner corners.
//
// A full-screen layer surface that reserves no space (BarExclusion does). Its
// input region is the frame only, so clicks in the desktop area inside the
// frame, including the rounded corners, reach the windows below. The frame
// uses the `surface` colour with `surfaceOpacity`; blur comes from the
// compositor's layer rule for the "mao-shell-frame" namespace. With the
// visual profile's blur off (ThemeService.blurEnabled, P5-013) the frame
// moves to "mao-shell-plain", which no rule matches.
//
// Each bar has a visibility mode (BarEdgeState): the frame follows the
// thickness each bar currently shows, an inner corner's radius scales with
// the less shown of the two bars meeting there, and the widgets of a bar that is hidden
// or retracted slide out of view.
//
// The open panel of this monitor (PanelHost) is drawn as part of the same
// shape and input region. While a pinned panel is open the frame takes
// keyboard focus and a Hyprland focus grab, so Escape or a click outside
// closes it.
//
// Hover bulge (P5-002, settings `bars.hover.*`, Settings → Animations): one soft swelling of the
// desktop hole's border, as part of the frame's own shape, follows the pointer
// on any bar, sliding round the corners from one bar to the next, and settles
// back when the pointer leaves. The input region
// does not change, so the swelling never takes clicks from the windows below.
//
// Desktop Edit Mode (EditModeService, P4-020): every bar is shown at full
// size (also hidden and auto-hide ones; what they reserve does not change),
// the frame takes all input of its monitor for the edit layer, the desktop
// area is dimmed, and the monitor where edit mode started shows the edit
// panel and takes the keyboard.
//
// A new wallpaper (ThemeService.reveal, P5-005): the bars go away under the
// selector and slide back in from their sides with the old colours (drawn
// directly); then the frame is drawn through two layers, a still picture of
// the old colours and the live frame with the new ones, and a mask wipes from
// one to the other: the top and bottom bars from their ends to the middle,
// the left bar from the top down and the right bar from the bottom up.
// Quickshell creates PanelWindow at runtime; the linter wrongly reports it as uncreatable.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    required property var screenScope
    // Enabled widgets per edge, from widgetRegistry.normalize.
    property var widgets: ({ top: [], bottom: [], left: [], right: [] })
    // Validated visibility mode per edge.
    property var modes: ({ top: "always", bottom: "always", left: "always", right: "always" })

    readonly property int innerRadius: ThemeService.radiusLg
    readonly property bool editing: EditModeService.active
    readonly property bool editScreen: root.editing && EditModeService.screen === (root.screenScope?.name ?? "")
    // The modes the bars show: all "always" while editing.
    readonly property var shownModes: root.editing ? ({ top: "always", bottom: "always", left: "always", right: "always" }) : root.modes

    // Thickness shown by each bar right now.
    readonly property real topShown: topState.shown
    readonly property real bottomShown: bottomState.shown
    readonly property real leftShown: leftState.shown
    readonly property real rightShown: rightState.shown

    // The desktop area inside the frame, in window coordinates.
    readonly property rect inner: Qt.rect(root.leftShown, root.topShown,
        Math.max(0, root.width - root.leftShown - root.rightShown),
        Math.max(0, root.height - root.topShown - root.bottomShown))

    readonly property real topLeftRadius: Logic.cornerRadius(root.topShown, ThemeService.barThicknessTop, root.leftShown, ThemeService.barThickness, root.innerRadius)
    readonly property real topRightRadius: Logic.cornerRadius(root.topShown, ThemeService.barThicknessTop, root.rightShown, ThemeService.barThickness, root.innerRadius)
    readonly property real bottomLeftRadius: Logic.cornerRadius(root.bottomShown, ThemeService.barThickness, root.leftShown, ThemeService.barThickness, root.innerRadius)
    readonly property real bottomRightRadius: Logic.cornerRadius(root.bottomShown, ThemeService.barThickness, root.rightShown, ThemeService.barThickness, root.innerRadius)

    // Hover bulge: its size for the setting and motion level.
    readonly property var bulgeSize: Logic.bulge(ConfigService.values.bars?.hover, ThemeService.motion)

    // One swelling for the whole frame: it runs along the desktop hole's
    // border, around the corners, to wherever the pointer is on any bar.
    readonly property var holeSegments: Logic.perimeter(root.inner,
        { tl: root.topLeftRadius, tr: root.topRightRadius, br: root.bottomRightRadius, bl: root.bottomLeftRadius })
    readonly property var pointedBar: [root.topEdge, root.bottomEdge, root.leftEdge, root.rightEdge].find(e => e.visible && e.pointerOver) ?? null

    Item {
        id: bulge

        readonly property real total: Logic.perimeterLength(root.holeSegments)
        // Where the pointer is along the border, or NaN. Not on the bottom bar
        // while the audio wave shows: its shape would show through the wave.
        readonly property real target: root.pointedBar !== null && !root.editing && root.bulgeSize.on
            && !(root.pointedBar === root.bottomEdge && wave.shown)
            ? Logic.nearestOnPerimeter(root.holeSegments, root.pointedBar.pointerAt.x, root.pointedBar.pointerAt.y) : NaN
        // Not wrapped: it moves the short way round from where it is.
        property real center: 0
        // 0 to 1 (a little more while the spring overshoots): how present the
        // effect is; the swelling and the lens follow it.
        property real presence: isNaN(bulge.target) ? 0 : 1
        readonly property real amplitude: bulge.presence * root.bulgeSize.amplitude
        property bool snap: true
        // The open panel takes the swelling's place: it grows out of it.
        // The bottom border is lowered where the audio wave runs, so the bar
        // can shrink below it (wave.dip).
        readonly property var points: Wave.dip(Logic.holePoints(root.holeSegments, bulge.center, root.bulgeSize.half,
            bulge.amplitude * Math.max(0, 1 - panel.openness), root.panelTab), root.inner.y + root.inner.height, wave.cut, wave.dip)
            .map(p => Qt.point(p.x, p.y))

        // Where the swelling is now, and how far it has grown (0 to about 1).
        readonly property point at: {
            const p = Logic.pointOnPerimeter(root.holeSegments, bulge.center);
            return Qt.point(p.x, p.y);
        }
        readonly property real grown: Math.max(0, bulge.presence)

        visible: false

        onTargetChanged: {
            if (isNaN(bulge.target) || !(bulge.total > 0))
                return;
            let delta = (bulge.target - bulge.center) % bulge.total;
            if (delta > bulge.total / 2)
                delta -= bulge.total;
            else if (delta < -bulge.total / 2)
                delta += bulge.total;
            // A new swelling starts at the pointer; a running one follows it.
            bulge.snap = bulge.presence < 0.05;
            bulge.center = bulge.center + delta;
            bulge.snap = false;
        }

        Behavior on presence {
            enabled: ThemeService.moving

            SpringFollow {}
        }

        Behavior on center {
            enabled: ThemeService.moving && !bulge.snap

            SpringFollow {}
        }
    }

    // The audio wave (P5-011, VisualizerService, Settings → Sound wave): the
    // bottom border rises with the music beside the media widget (or the
    // middle of the bar), on the sides chosen, from a lowered border (the bar
    // is thinner there while the sound runs). Drawn on the GPU (wave.frag) on
    // its own surface under the windows (waveWindow), in the frame's colour so
    // it reads as the bar itself, while the frame's shape changes only when
    // the regions or the dip do. Only while the bottom bar shows and cava runs.
    VisualizerConsumer {
        active: VisualizerService.enabled && !root.editing && bottomEdge.visible
    }

    Item {
        id: wave

        readonly property var settings: VisualizerService.settings
        readonly property real rise: Math.max(4, Math.min(60, wave.settings.height ?? 32))
        readonly property string style: ["wave", "bars", "ripple"].includes(wave.settings.style) ? wave.settings.style : "wave"
        readonly property bool bars: wave.style === "bars"
        readonly property bool ripple: wave.style === "ripple"
        // While the sound runs the bar is lower beside the player, so the
        // wave starts lower and moves more (the hole's border is cut down:
        // waveLogic.dip); it goes down and back up smoothly.
        // The sound runs for this wave (cava may also run only for the audio
        // panel's ring while the wave is off).
        readonly property bool live: VisualizerService.running && VisualizerService.enabled
        property real dip: wave.live ? Math.round(root.bottomShown * Wave.dipShare(wave.settings.lower)) : 0
        readonly property bool shown: wave.live || wave.dip > 0

        Behavior on dip {
            MoveAnimation {
                speed: "slow"
            }
        }
        // cava frames with the fraction since the last one, every frame
        // drawn while the wave moves (smooth between cava's 30 per second).
        property real clock: 0
        // Where it runs: beside the media widget, up to the other widgets of
        // the bottom bar, found again when the bar's widgets or size change.
        property var target: []
        // The targets of the last frames (one per frame: while a panel moves,
        // its position and size change one after the other), newest first, and from them what
        // the wave covers and where the border is lowered (Wave.overlapped).
        property var recent: [[]]
        // With the target of this frame too, so the lowered border never runs
        // into the panel.
        readonly property var spans: Wave.overlapped([wave.target].concat(wave.recent))
        readonly property var regions: wave.spans.wave
        readonly property var cut: wave.spans.cut

        function aim(regs: var) {
            // Only a real change: the hole's outline is rebuilt with them.
            if (JSON.stringify(regs) !== JSON.stringify(wave.target))
                wave.target = regs;
        }

        function place() {
            if (!wave.shown) {
                wave.aim([]);
                return;
            }
            const media = root.widgets.bottom.find(w => w.type === "media");
            const host = media ? bottomEdge.findHost(media.id) : null;
            const at = host !== null && host.visible ? host.mapToItem(root.contentItem, 0, 0) : null;
            let gapLeft = at !== null ? at.x : NaN, gapRight = at !== null ? at.x + host.width : NaN;
            // The other widgets: the wave stops where they are.
            const taken = [];
            // A panel open on the bottom bar is wider than its widget: the
            // wave and the lowered border leave its whole width free. The
            // player's own panel widens the player's gap; another one is
            // like a widget, so the wave runs up to its edges.
            const p = root.panelRect;
            if (panel.edge === "bottom" && p.width > 0) {
                const overPlayer = Number.isFinite(gapLeft) && p.x < gapRight && p.x + p.width > gapLeft;
                if (overPlayer) {
                    gapLeft = Math.min(gapLeft, p.x);
                    gapRight = Math.max(gapRight, p.x + p.width);
                } else {
                    taken.push({ a: p.x, b: p.x + p.width });
                }
            }
            // One open on a side bar down to the wave: the wave ends where the
            // panel joins the bottom bar, not behind it.
            const side = panel.visible ? Wave.sideSpan(root.panelInput, panel.edge, root.inner.x, root.inner.x + root.inner.width,
                root.inner.y + root.inner.height, wave.rise, ThemeService.radiusLg, gapLeft, gapRight) : null;
            if (side !== null)
                taken.push(side);
            for (const w of root.widgets.bottom) {
                if (media && w.id === media.id)
                    continue;
                const other = bottomEdge.findHost(w.id);
                if (other === null || !other.visible || other.width <= 0)
                    continue;
                const o = other.mapToItem(root.contentItem, 0, 0);
                taken.push({ a: o.x, b: o.x + other.width });
            }
            const room = Wave.bounds(root.inner.x + root.bottomLeftRadius, root.inner.x + root.inner.width - root.bottomRightRadius,
                gapLeft, gapRight, taken);
            const regs = Wave.regions(room.left, room.right, room.gapLeft, room.gapRight, wave.settings.sides ?? "both", ThemeService.spacingMd)
                .map(r => ({ a: Math.round(r.a), b: Math.round(r.b), toward: r.toward }));
            wave.aim(regs);
        }

        visible: false
        onShownChanged: wave.place()
        Component.onCompleted: wave.place()

        Connections {
            target: root

            function onInnerChanged() {
                wave.place();
            }
            function onWidgetsChanged() {
                Qt.callLater(wave.place);
            }
            function onPanelRectChanged() {
                wave.place();
            }
        }

        FrameAnimation {
            running: wave.live && wave.ripple && wave.regions.length > 0
            onTriggered: wave.clock = VisualizerService.frames
                + Math.min(1, Math.max(0, (Date.now() - VisualizerService.frameTime) * VisualizerService.framerate / 1000))
        }

        // Takes the target of each frame until the last ones are the same.
        FrameAnimation {
            running: wave.recent.length > 1 || wave.recent[0] !== wave.target
            onTriggered: {
                const next = [wave.target].concat(wave.recent).slice(0, Wave.LAG);
                wave.recent = next.every(r => r === wave.target) ? [wave.target] : next;
            }
        }

        // The media widget's size changes with the track (and other widgets'
        // with their content).
        Timer {
            interval: 1000
            repeat: true
            running: wave.shown
            onTriggered: wave.place()
        }
    }

    // The audio wave's own surface, under the windows (layer Bottom): the
    // wave never covers a window. The frame above keeps the bar's lowered
    // border (wave.dip), so the wave shows through it there. Same namespace
    // as the frame, so the compositor blurs it the same way. Takes no input.
    // qmllint disable uncreatable-type
    PanelWindow {
        // qmllint enable uncreatable-type
        id: waveWindow

        screen: root.screenScope.screen
        visible: wave.regions.length > 0
        anchors {
            bottom: true
            left: true
            right: true
        }
        // From the wave's highest point down to the screen's bottom edge.
        implicitHeight: Math.max(1, Math.ceil(root.bottomShown + wave.rise))
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: ThemeService.blurEnabled ? "mao-shell-frame" : "mao-shell-plain"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // The audio wave: the bottom bar itself rising, in the frame's colour,
        // from the bottom border up to its largest rise.
        ShaderEffect {
            id: waveEffect

            readonly property var values: VisualizerService.values
            readonly property color surfaceColor: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, ThemeService.surfaceOpacity)
            readonly property color accentColor: ThemeService.accent
            readonly property color primaryColor: ThemeService.primary
            readonly property color secondaryColor: ThemeService.secondary

            function region(i: int): vector4d {
                const r = wave.regions[i];
                return r ? Qt.vector4d(r.a - x, r.b - x, r.toward === "b" ? 1 : 0,
                    Wave.phase(wave.clock, r.a, r.b, VisualizerService.history.length, Wave.WAVELENGTH)) : Qt.vector4d(0, 0, 0, 0);
            }
            function hist(k: int): vector4d {
                const h = VisualizerService.history;
                return Qt.vector4d(h[k] ?? 0, h[k + 1] ?? 0, h[k + 2] ?? 0, h[k + 3] ?? 0);
            }
            function four(k: int): vector4d {
                const v = values;
                return Qt.vector4d(v[k] ?? 0, v[k + 1] ?? 0, v[k + 2] ?? 0, v[k + 3] ?? 0);
            }

            visible: wave.regions.length > 0
            x: root.inner.x
            y: 0
            width: root.inner.width
            height: wave.rise + wave.dip
            property size size: Qt.size(width, height)
            property vector4d first: region(0)
            property vector4d second: region(1)
            property real rise: wave.rise
            property real dip: wave.dip
            // The frame's own colour, premultiplied: the wave is the bar itself
            // rising.
            property vector4d color: Qt.vector4d(surfaceColor.r * surfaceColor.a, surfaceColor.g * surfaceColor.a,
                surfaceColor.b * surfaceColor.a, surfaceColor.a)
            // The palette's accent at the top, with the frame's opacity, premultiplied.
            property vector4d accent: Qt.vector4d(accentColor.r * surfaceColor.a, accentColor.g * surfaceColor.a,
                accentColor.b * surfaceColor.a, surfaceColor.a)
            // The palette's primary and secondary between them (low to high),
            // with the frame's opacity too.
            property vector4d low: Qt.vector4d(primaryColor.r * surfaceColor.a, primaryColor.g * surfaceColor.a,
                primaryColor.b * surfaceColor.a, surfaceColor.a)
            property vector4d mid: Qt.vector4d(secondaryColor.r * surfaceColor.a, secondaryColor.g * surfaceColor.a,
                secondaryColor.b * surfaceColor.a, surfaceColor.a)
            property real gradient: (wave.settings.gradient ?? true) ? 1 : 0
            // A new wallpaper: the wave keeps the old colours until the
            // frame's sweep (reveal) reaches it. The old ones are taken while
            // the frames take their picture of them ("swapping").
            property vector4d oldColor
            property vector4d oldAccent
            property vector4d oldLow
            property vector4d oldMid
            property real wipe: reveal.stage === "sweeping" ? reveal.wipe : 1
            property real originX: x
            property real screenWidth: waveWindow.width
            property vector4d v0: four(0)
            property vector4d v1: four(4)
            property vector4d v2: four(8)
            property vector4d v3: four(12)
            property vector4d v4: four(16)
            property vector4d v5: four(20)
            property vector4d h0: hist(0)
            property vector4d h1: hist(4)
            property vector4d h2: hist(8)
            property vector4d h3: hist(12)
            property vector4d h4: hist(16)
            property vector4d h5: hist(20)
            property vector4d h6: hist(24)
            property vector4d h7: hist(28)
            property real shift: Math.max(0, Math.min(1, wave.clock - VisualizerService.frames))
            property real style: wave.ripple ? 2 : wave.bars ? 1 : 0
            property real barWidth: Wave.BAR_WIDTH
            property real barGap: Wave.BAR_GAP
            property real wavelength: Wave.WAVELENGTH

            Connections {
                target: ThemeService

                function onRevealChanged() {
                    if (ThemeService.reveal !== "swapping")
                        return;
                    waveEffect.oldColor = waveEffect.color;
                    waveEffect.oldAccent = waveEffect.accent;
                    waveEffect.oldLow = waveEffect.low;
                    waveEffect.oldMid = waveEffect.mid;
                }
            }
            fragmentShader: `file://${Quickshell.shellPath("assets/shaders/wave.frag.qsb")}`
        }
    }

    // The open panel's rectangle (empty when closed) and its corner radii,
    // rounded on the side away from its bar.
    readonly property rect panelRect: panel.visible ? Qt.rect(panel.x, panel.y, panel.width, panel.height) : Qt.rect(0, 0, 0, 0)
    readonly property real panelFarRadius: panel.radius
    // The open panel as part of the hole's border (P5-004).
    readonly property var panelTab: Logic.panelTab(root.holeSegments, panel.edge, root.panelRect, panel.snapLow, panel.snapHigh,
        root.panelFarRadius, ThemeService.radiusLg, panel.visible ? panel.parts : [])
    // The input region of a stepped panel: its parts, else its rectangle.
    readonly property var panelInput: panel.visible && panel.parts.length > 0 ? panel.parts : [root.panelRect]
    readonly property bool panelPinned: panel.pinned

    // The WidgetHost found by this panel name on any bar; for a module panel
    // (PanelService.registerPanel) without a widget here, the middle of the
    // bar it was registered for (right by default); else null.
    function findHost(id: string): var {
        for (const edge of [topEdge, bottomEdge, leftEdge, rightEdge]) {
            const host = edge.findHost(id);
            if (host !== null)
                return host;
        }
        if (PanelService.panelComponent(id) === null)
            return null;
        const edge = PanelService.panelEdge(id);
        const align = PanelService.panelAlign(id);
        for (let i = 0; i < moduleAnchors.count; i++) {
            const a = moduleAnchors.itemAt(i) as ModuleAnchor;
            if (a !== null && a.edge === edge && a.align === align)
                return a;
        }
        return null;
    }

    // Where a module panel grows from when no widget on this monitor opens it:
    // the start, middle or end of a bar (start is left or top). They have
    // what PanelHost reads from a WidgetHost.
    Repeater {
        id: moduleAnchors

        model: Logic.MODULE_ANCHORS

        ModuleAnchor {}

        onItemAdded: (index, item) => (item as ModuleAnchor).frame = root
    }

    component ModuleAnchor: Item {
        id: anchor

        required property var modelData
        // The BarFrame (an inline component does not see its ids).
        property var frame: null
        readonly property string edge: anchor.modelData.edge
        readonly property string align: anchor.modelData.align
        readonly property var panelComponent: null
        readonly property bool hovered: false
        readonly property bool vertical: anchor.edge === "left" || anchor.edge === "right"
        // Along the bar: its inner start, middle or end.
        readonly property real along: {
            if (anchor.frame === null)
                return 0;
            const lo = anchor.vertical ? anchor.frame.inner.y : anchor.frame.inner.x;
            const len = anchor.vertical ? anchor.frame.inner.height : anchor.frame.inner.width;
            return anchor.align === "start" ? lo : anchor.align === "end" ? lo + len : lo + len / 2;
        }

        x: anchor.frame === null ? 0 : anchor.edge === "left" ? anchor.frame.leftShown / 2 : anchor.edge === "right" ? anchor.frame.width - anchor.frame.rightShown / 2 : anchor.along
        y: anchor.frame === null ? 0 : anchor.edge === "top" ? anchor.frame.topShown / 2 : anchor.edge === "bottom" ? anchor.frame.height - anchor.frame.bottomShown / 2 : anchor.along
        width: 0
        height: 0
    }

    // Bar areas, where widgets are placed.
    readonly property alias topEdge: topEdge
    readonly property alias bottomEdge: bottomEdge
    readonly property alias leftEdge: leftEdge
    readonly property alias rightEdge: rightEdge

    screen: root.screenScope.screen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    mask: Region {
        width: root.width
        height: root.height

        Region {
            intersection: Intersection.Subtract
            x: root.inner.x
            y: root.inner.y
            width: root.inner.width
            height: root.inner.height
            topLeftRadius: root.topLeftRadius
            topRightRadius: root.topRightRadius
            bottomLeftRadius: root.bottomLeftRadius
            bottomRightRadius: root.bottomRightRadius
        }

        Region {
            intersection: Intersection.Combine
            // Everything while a drag that started in the panel goes on: the
            // compositor ends it when the pointer leaves the input region.
            x: panel.held ? 0 : root.panelInput[0].x
            y: panel.held ? 0 : root.panelInput[0].y
            width: panel.held ? root.width : root.panelInput[0].width
            height: panel.held ? root.height : root.panelInput[0].height
        }

        // A stepped panel's second part.
        Region {
            intersection: Intersection.Combine
            x: root.panelInput[1]?.x ?? 0
            y: root.panelInput[1]?.y ?? 0
            width: root.panelInput[1]?.width ?? 0
            height: root.panelInput[1]?.height ?? 0
        }

        // Everything while editing.
        Region {
            intersection: Intersection.Combine
            width: root.editing ? root.width : 0
            height: root.editing ? root.height : 0
        }

        Region {
            intersection: Intersection.Combine
            x: cards.x
            y: cards.y
            width: cards.visible ? cards.width : 0
            height: cards.visible ? cards.height : 0
        }
    }

    WlrLayershell.namespace: ThemeService.blurEnabled ? "mao-shell-frame" : "mao-shell-plain"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: root.panelPinned || root.editScreen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // The grab starts a moment after the pinned panel opens: the frame must
    // already accept keyboard focus (Exclusive) when Hyprland applies the
    // grab, otherwise the grab is cleared at once and the panel closes.
    HyprlandFocusGrab {
        id: grab

        active: root.panelPinned && grabDelay.ready
        windows: [root]
        onCleared: {
            if (root.panelPinned)
                PanelService.close(PanelService.activeName);
        }
    }

    Timer {
        id: grabDelay

        property bool ready: false

        interval: 50
        onTriggered: grabDelay.ready = true
    }

    onPanelPinnedChanged: {
        grabDelay.ready = false;
        if (root.panelPinned)
            grabDelay.restart();
        else
            grabDelay.stop();
    }

    // The frame and the bars, drawn through the reveal layers while a new
    // wallpaper's colours come in.
    Item {
        id: frameLayer

        anchors.fill: parent

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Qt.rgba(ThemeService.surface.r, ThemeService.surface.g, ThemeService.surface.b, ThemeService.surfaceOpacity)
                strokeColor: "transparent"
                strokeWidth: 0
                fillRule: ShapePath.OddEvenFill

                // One pixel past the window on every side: a hole edge that
                // coincides with the outer one (a hidden bar) is filled wrongly by
                // the curve renderer.
                PathRectangle {
                    x: -1
                    y: -1
                    width: root.width + 2
                    height: root.height + 2
                }

                // The desktop area with the hover swelling (one closed polyline;
                // corners as short segments).
                PathPolyline {
                    path: bulge.points
                }
            }
        }

        // Widgets keep the bar's full size and slide with the shown thickness;
        // the window edge clips them. Widgets of a hidden or retracted bar are not
        // visible, so they stop what they only do while shown (polling).
        BarEdge {
            id: topEdge

            edge: "top"
            screenScope: root.screenScope
            widgets: root.widgets.top
            lensAlong: bulge.at.x - x
            lensWeight: bulge.grown * Logic.lensWeight("top", bulge.at, root.inner, root.bulgeSize.lensHalf)
            lensHalf: root.bulgeSize.lensHalf
            lensLift: root.bulgeSize.lift
            lensZoom: root.bulgeSize.zoom
            visible: root.shownModes.top !== "hidden" && root.topShown > ThemeService.barIndicatorThickness
            x: 0
            y: root.topShown - ThemeService.barThicknessTop
            width: root.width
            height: ThemeService.barThicknessTop
        }

        BarEdge {
            id: bottomEdge

            edge: "bottom"
            screenScope: root.screenScope
            widgets: root.widgets.bottom
            lensAlong: bulge.at.x - x
            lensWeight: bulge.grown * Logic.lensWeight("bottom", bulge.at, root.inner, root.bulgeSize.lensHalf)
            lensHalf: root.bulgeSize.lensHalf
            lensLift: root.bulgeSize.lift
            lensZoom: root.bulgeSize.zoom
            visible: root.shownModes.bottom !== "hidden" && root.bottomShown > ThemeService.barIndicatorThickness
            x: 0
            y: root.height - root.bottomShown
            width: root.width
            height: ThemeService.barThickness
        }

        BarEdge {
            id: leftEdge

            edge: "left"
            screenScope: root.screenScope
            widgets: root.widgets.left
            lensAlong: bulge.at.y - y
            lensWeight: bulge.grown * Logic.lensWeight("left", bulge.at, root.inner, root.bulgeSize.lensHalf)
            lensHalf: root.bulgeSize.lensHalf
            lensLift: root.bulgeSize.lift
            lensZoom: root.bulgeSize.zoom
            visible: root.shownModes.left !== "hidden" && root.leftShown > ThemeService.barIndicatorThickness
            x: root.leftShown - ThemeService.barThickness
            y: root.topShown
            width: ThemeService.barThickness
            height: root.inner.height
        }

        BarEdge {
            id: rightEdge

            edge: "right"
            screenScope: root.screenScope
            widgets: root.widgets.right
            lensAlong: bulge.at.y - y
            lensWeight: bulge.grown * Logic.lensWeight("right", bulge.at, root.inner, root.bulgeSize.lensHalf)
            lensHalf: root.bulgeSize.lensHalf
            lensLift: root.bulgeSize.lift
            lensZoom: root.bulgeSize.zoom
            visible: root.shownModes.right !== "hidden" && root.rightShown > ThemeService.barIndicatorThickness
            x: root.width - root.rightShown
            y: root.topShown
            width: ThemeService.barThickness
            height: root.inner.height
        }
    }

    // The reveal of a new wallpaper's colours (see the top of the file).
    Item {
        id: reveal

        readonly property string stage: ThemeService.reveal
        // Only for the sweep: the bars come in drawn directly.
        readonly property bool active: reveal.stage === "swapping" || reveal.stage === "sweeping"
        // 0: all old colours, 1: all new ones.
        property real wipe: 0

        anchors.fill: parent
        visible: reveal.active

        onStageChanged: {
            sweep.stop();
            reveal.wipe = 0;
            if (reveal.stage === "sweeping")
                sweep.start();
        }

        NumberAnimation {
            id: sweep

            target: reveal
            property: "wipe"
            from: 0
            to: 1
            duration: ThemeService.paletteDuration
            easing.type: Easing.InOutCubic
        }

        // The old colours: live for a moment, then kept still.
        ShaderEffectSource {
            id: oldColors

            anchors.fill: parent
            sourceItem: reveal.active ? frameLayer : null
            hideSource: reveal.active
            live: reveal.stage === "swapping"
            visible: false
        }

        ShaderEffectSource {
            id: newColors

            anchors.fill: parent
            sourceItem: reveal.stage === "sweeping" ? frameLayer : null
            hideSource: reveal.active
            visible: false
        }

        // Where the new colours are already on (opaque) and where not yet.
        Item {
            id: wipeMask

            readonly property real along: reveal.wipe * root.width / 2
            readonly property real down: reveal.wipe * root.height
            readonly property real reach: root.innerRadius

            anchors.fill: parent
            layer.enabled: true
            visible: false

            Rectangle {
                width: wipeMask.along
                height: root.topShown + wipeMask.reach
            }

            Rectangle {
                x: root.width - wipeMask.along
                width: wipeMask.along
                height: root.topShown + wipeMask.reach
            }

            Rectangle {
                y: root.height - root.bottomShown - wipeMask.reach
                width: wipeMask.along
                height: root.bottomShown + wipeMask.reach
            }

            Rectangle {
                x: root.width - wipeMask.along
                y: root.height - root.bottomShown - wipeMask.reach
                width: wipeMask.along
                height: root.bottomShown + wipeMask.reach
            }

            Rectangle {
                width: root.leftShown + wipeMask.reach
                height: wipeMask.down
            }

            Rectangle {
                x: root.width - root.rightShown - wipeMask.reach
                y: root.height - wipeMask.down
                width: root.rightShown + wipeMask.reach
                height: wipeMask.down
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: oldColors
            maskEnabled: true
            maskInverted: true
            maskSource: wipeMask
        }

        MultiEffect {
            anchors.fill: parent
            visible: reveal.stage === "sweeping"
            source: newColors
            maskEnabled: true
            maskSource: wipeMask
        }
    }

    // The desktop area, dimmed while editing.
    Rectangle {
        visible: root.editing
        x: root.inner.x
        y: root.inner.y
        width: root.inner.width
        height: root.inner.height
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: ThemeService.scrim
        opacity: 0.35
    }

    // Visibility state per bar; each one covers the strip its bar shows, so
    // hovering the indicator line of an auto-hide bar reveals it.
    BarEdgeState {
        id: topState

        away: ThemeService.reveal === "away"
        delay: 0 * ThemeService.revealStagger
        mode: root.shownModes.top
        held: panel.visible && panel.edge === "top"
        full: ThemeService.barThicknessTop
        x: 0
        y: 0
        width: root.width
        height: topState.shown
    }

    BarEdgeState {
        id: bottomState

        away: ThemeService.reveal === "away"
        delay: 2 * ThemeService.revealStagger
        mode: root.shownModes.bottom
        held: panel.visible && panel.edge === "bottom"
        full: ThemeService.barThickness
        x: 0
        y: root.height - bottomState.shown
        width: root.width
        height: bottomState.shown
    }

    BarEdgeState {
        id: leftState

        away: ThemeService.reveal === "away"
        delay: 3 * ThemeService.revealStagger
        mode: root.shownModes.left
        held: panel.visible && panel.edge === "left"
        full: ThemeService.barThickness
        x: 0
        y: root.topShown
        width: leftState.shown
        height: root.inner.height
    }

    BarEdgeState {
        id: rightState

        away: ThemeService.reveal === "away"
        delay: 1 * ThemeService.revealStagger
        mode: root.shownModes.right
        held: panel.visible && panel.edge === "right"
        full: ThemeService.barThickness
        x: root.width - rightState.shown
        y: root.topShown
        width: rightState.shown
        height: root.inner.height
    }

    // Hidden while a panel is open on this monitor: it could cover them.
    NotificationCards {
        id: cards

        visible: (cards.count > 0 || cards.leaving) && !panel.visible && !root.editing && PanelService.resolveScreen("") === (root.screenScope?.name ?? "")
        x: root.width - root.rightShown - cards.width
        y: root.height - root.bottomShown - root.innerRadius - cards.height
        maxHeight: root.inner.height - 2 * root.innerRadius
    }

    EditLayer {
        anchors.fill: parent
        edges: [topEdge, bottomEdge, leftEdge, rightEdge]
    }

    Loader {
        id: editPanel

        active: root.editScreen
        x: root.inner.x + (root.inner.width - editPanel.width) / 2
        y: root.inner.y + (root.inner.height - editPanel.height) / 2

        sourceComponent: EditPanel {
            focus: true
            Component.onCompleted: forceActiveFocus()
        }
    }

    PanelHost {
        id: panel

        frame: root
        screenScope: root.screenScope
    }

    FocusWatch {}
}
