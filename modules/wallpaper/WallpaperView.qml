pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.inputs
import qs.components.motion
import qs.components.panels
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.wallpaper

// The selector's content (COMPONENT_SPECS.md §20.1), over the whole monitor:
//   - behind everything, the image previewed (under the pointer, else the
//     selected one) at full size, cross-faded;
//   - a toolbar: the previewed image's name, the search and the colour
//     filter (one swatch per colour family of the images' Wallust palettes);
//   - a carousel of slanted cards, the selected one large in the middle;
//   - the previewed image's Wallust palette (made ahead of time), and the
//     state or the keys.
// The search field keeps the focus: Left/Right (Page Up/Down, Home/End) move
// the selection, Up/Down change the colour filter, Enter applies. A click
// applies a card to every monitor; hovering only previews. The first card is
// always "random": it shows the image it will apply, picked when the panel
// opens and again only when the search or filter leaves it out (user
// decision, 2026-12-06: it does not change when the selection passes it).
// Applying (P5-005, user request 2026-12-06): the image is already on screen
// as the preview, so the carousel and the toolbar fade away at once, leaving
// it alone and still; awww sets it without a transition and the panel closes
// once awww shows it (done), while mao-shell's colours blend to its palette.
// The last filter, shown when there are any, is the animated wallpapers of
// Wallpaper Engine (EngineService, §20.6): their cards and backdrop are their
// previews, and the panel closes once the background itself is on screen.
// When applying fails the selector comes back with the error. Escape or a
// click outside closes it.
FocusScope {
    id: root

    signal done

    // Once applied, the selector goes at once (SurfaceWindow): its preview is
    // the image awww now shows, so a fade or shrink would only show a jump.
    readonly property bool closeStill: root.committing && !root.engineWanted

    property string tone: ""
    readonly property bool animatedTone: root.tone === "animated"
    readonly property var shown: root.animatedTone ? EngineService.filter(field.text) : WallpaperService.filter(field.text, root.tone)
    // The image the random card will apply.
    property var randomPick: null
    readonly property var randomEntry: ({ random: true, path: "", key: "", name: "", rel: "" })
    readonly property var entries: root.shown.length > 0 ? [root.randomEntry].concat(root.shown) : []
    // The carousel is endless (user request, 2026-12-06): the cards are
    // repeated `copies` times and the selection is kept in the middle copy,
    // so there are always cards on both sides and the last one is followed
    // by the first. Enough copies to fill the sides when there are few cards.
    readonly property int copies: root.entries.length < 2 ? 1 : 2 * Math.ceil(8 / root.entries.length) + 1
    readonly property int middle: Math.floor(root.copies / 2) * root.entries.length
    readonly property var ring: {
        let out = [];
        for (let i = 0; i < root.copies; i++)
            out = out.concat(root.entries);
        return out;
    }
    // The selected entry, whichever copy is on screen.
    readonly property int selected: carousel.currentIndex < 0 || root.entries.length === 0 ? -1 : carousel.currentIndex % root.entries.length
    // True while the selection jumps to another copy, without animations.
    property bool jumping: false
    // The entry to keep selected when the cards are rebuilt (a new scan,
    // search or filter puts the view back at its first copy).
    property int wanted: 0
    property var hovered: null
    // Where the pointer was at the last keyboard move: cards moving under a
    // still pointer do not take over the preview until the pointer moves.
    property point keyPointer: Qt.point(-1, -1)
    readonly property var previewedEntry: root.hovered ?? root.entries[root.selected] ?? null
    readonly property bool previewRandom: root.previewedEntry?.random === true
    // Applying: the image chosen, kept on screen while the rest fades away.
    property bool committing: false
    property var committed: null
    // The image itself (the pick for the random card).
    readonly property var previewed: root.committed ?? (root.previewRandom ? root.randomPick : root.previewedEntry)
    // The cards shown; frozen while applying, so a rescan does not move them.
    property var cards: []

    onRingChanged: {
        if (!root.committing)
            root.cards = root.ring;
    }
    readonly property var shownPalette: root.previewed === null ? null : WallpaperService.paletteOf(root.previewed.key)
    readonly property var tones: [""].concat(WallpaperService.swatches.map(s => s.tone)).concat(EngineService.items.length > 0 ? ["animated"] : [])
    property string error: ""
    // The image this panel asked for, until awww shows it.
    property string requested: ""
    // It is an animated one: `requested` is its id.
    property bool engineWanted: false

    // Card geometry, from the monitor's size.
    readonly property real cardHeight: Math.round(Math.min(root.height * 0.42, root.width * 0.26))
    readonly property real cardWidth: Math.round(root.cardHeight * 1.45)
    readonly property real sideWidth: Math.round(root.cardHeight * 0.4)

    function reroll() {
        root.randomPick = root.animatedTone ? EngineService.random(field.text) : WallpaperService.randomImage(field.text, root.tone);
    }

    // `index` is the entry's; `at` the card clicked, when there is one.
    function applyAt(index: int, at: int) {
        const entry = root.entries[index] ?? null;
        if (entry === null)
            return;
        if (root.committing)
            return;
        root.wanted = index;
        const image = entry.random ? root.randomPick : entry;
        const path = image?.path ?? "";
        const engine = image?.engine ?? "";
        const e = engine !== "" ? EngineService.apply(engine) : path === "" ? "wallpaper.error.notFound" : WallpaperService.applyNow(path);
        root.error = e === "" ? "" : TranslationService.tr(e);
        root.requested = e !== "" ? "" : engine !== "" ? engine : path;
        root.engineWanted = engine !== "";
        if (e === "") {
            // The bars go away and keep their colours until the selector has gone.
            ThemeService.revealPalette();
            // Keep the carousel where it is, whatever changes now.
            carousel.currentIndex = carousel.currentIndex;
            root.committed = image;
            root.committing = true;
        }
    }

    function move(step: int) {
        const n = root.entries.length;
        if (n === 1)
            carousel.currentIndex = 0;
        else if (n > 1) {
            // Jump unseen to the copy from which the move ends in the middle one.
            const target = root.middle + (((root.selected + step) % n) + n) % n;
            root.wanted = target - root.middle;
            root.jumpTo(target - step);
            carousel.currentIndex = target;
        }
        root.keyPointer = pointer.point.position;
        root.hovered = null;
    }

    // A card under the pointer previews it, unless the pointer has not moved
    // since the last keyboard move.
    function point(entry: var) {
        const at = pointer.point.position;
        if (at.x !== root.keyPointer.x || at.y !== root.keyPointer.y)
            root.hovered = entry;
    }

    HoverHandler {
        id: pointer
    }

    // Applying failed: the selector as it was.
    function comeBack() {
        ThemeService.releaseColors();
        root.committing = false;
        root.committed = null;
        root.requested = "";
        root.cards = root.ring;
    }

    // Back to the wanted entry in the middle copy.
    function recentre() {
        const n = root.entries.length;
        root.jumpTo(n === 0 ? -1 : root.middle + Math.min(root.wanted, n - 1));
    }

    // Select card `index` at once, without the move and resize animations.
    function jumpTo(index: int) {
        if (index === carousel.currentIndex)
            return;
        root.jumping = true;
        carousel.currentIndex = index;
        carousel.positionViewAtIndex(index, ListView.Center);
        root.jumping = false;
    }

    function cycleTone(step: int) {
        const i = root.tones.indexOf(root.tone);
        root.tone = root.tones[(Math.max(0, i) + step + root.tones.length) % root.tones.length];
    }

    // A new search or filter: the selection goes back to the start (the
    // first match when searching) and the pick must be among the matches.
    function restart() {
        root.wanted = field.text.trim() === "" && root.tone === "" ? 0 : 1;
        root.recentre();
        if (root.randomPick === null || !root.shown.some(i => i.path === root.randomPick.path))
            root.reroll();
    }

    onToneChanged: root.restart()
    onShownChanged: {
        if (root.randomPick === null || !root.shown.some(i => i.path === root.randomPick.path))
            root.reroll();
    }
    Component.onCompleted: {
        root.cards = root.ring;
        root.reroll();
    }
    // Gone (closed and its fade finished): the colours may change now.
    Component.onDestruction: {
        if (root.committing)
            ThemeService.releaseColors();
    }

    Connections {
        target: WallpaperService

        function onWallpaperSet(path: string) {
            if (!root.engineWanted && path === root.requested) {
                root.requested = "";
                root.done();
            }
        }

        // Applying failed: the selector comes back with the error.
        function onApplyErrorChanged() {
            if (WallpaperService.applyError !== "" && root.committing && !root.engineWanted)
                root.comeBack();
        }
    }

    Connections {
        target: EngineService

        function onShown(id: string) {
            if (root.engineWanted && id === root.requested) {
                root.requested = "";
                root.done();
            }
        }

        function onErrorChanged() {
            if (EngineService.error !== "" && root.committing && root.engineWanted) {
                root.error = TranslationService.tr(EngineService.error);
                root.comeBack();
            }
        }
    }

    Keys.onPressed: event => {
        if (root.committing) {
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Right)
            root.move(1);
        else if (event.key === Qt.Key_Left)
            root.move(-1);
        else if (event.key === Qt.Key_PageDown)
            root.move(5);
        else if (event.key === Qt.Key_PageUp)
            root.move(-5);
        else if (event.key === Qt.Key_Down)
            root.cycleTone(1);
        else if (event.key === Qt.Key_Up)
            root.cycleTone(-1);
        else
            return;
        event.accepted = true;
    }

    // --- The previewed image, full size -------------------------------------
    Item {
        id: backdrop

        // The image asked for, shown a moment after the preview settles so
        // moving over the cards does not decode every image on the way.
        property string target: ""
        // The layer on screen; the other one loads the next image and fades
        // in over it.
        property Image front: layerA

        anchors.fill: parent

        function settled() {
            const back = backdrop.front === layerA ? layerB : layerA;
            fade.stop();
            if (backdrop.front.source.toString() === backdrop.target) {
                // Back to the image on screen: drop whatever was fading in.
                backdrop.front.opacity = 1;
                back.opacity = 0;
                return;
            }
            back.opacity = 0;
            back.z = 1;
            backdrop.front.z = 0;
            back.source = backdrop.target;
            if (back.status === Image.Ready)
                backdrop.reveal(back);
        }

        function reveal(layer: Image) {
            if (layer === backdrop.front || layer.source.toString() !== backdrop.target)
                return;
            fade.target = layer;
            fade.restart();
        }

        Timer {
            id: settle

            interval: 120
            onTriggered: backdrop.settled()
        }

        Connections {
            target: root

            function onPreviewedChanged() {
                backdrop.target = root.previewed === null ? "" : `file://${root.previewed.path}`;
                settle.restart();
            }
        }

        Image {
            id: layerA

            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(backdrop.width, backdrop.height)
            asynchronous: true
            cache: false
            opacity: 0
            onStatusChanged: if (status === Image.Ready) backdrop.reveal(layerA)
        }

        Image {
            id: layerB

            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(backdrop.width, backdrop.height)
            asynchronous: true
            cache: false
            opacity: 0
            onStatusChanged: if (status === Image.Ready) backdrop.reveal(layerB)
        }

        SequentialAnimation {
            id: fade

            property Image target: null

            NumberAnimation {
                target: fade.target
                property: "opacity"
                to: 1
                duration: ThemeService.durationSlow
                easing.type: ThemeService.easing
            }
            ScriptAction {
                script: {
                    const old = backdrop.front;
                    backdrop.front = fade.target;
                    if (old !== fade.target)
                        old.opacity = 0;
                }
            }
        }

        // Keeps the toolbar and the carousel readable over any image.
        Rectangle {
            anchors.fill: parent
            z: 2
            color: ThemeService.scrim
            opacity: root.committing ? 0 : 0.45

            Behavior on opacity {
                FadeAnimation {}
            }
        }
    }

    // --- Toolbar --------------------------------------------------------------
    Surface {
        id: toolbar

        opacity: root.committing ? 0 : 1
        enabled: !root.committing

        Behavior on opacity {
            FadeAnimation {}
        }

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: stage.top
        anchors.bottomMargin: ThemeService.spacingXl
        width: Math.min(root.width - 2 * ThemeService.spacingXl, tools.implicitWidth + 2 * toolbar.padding)
        height: tools.implicitHeight + 2 * toolbar.padding
        translucent: true
        bordered: true
        radius: ThemeService.radiusLg
        padding: ThemeService.spacingMd

        MouseArea {
            anchors.fill: parent
            anchors.margins: -toolbar.padding
            acceptedButtons: Qt.AllButtons
        }

        Row {
            id: tools

            spacing: ThemeService.spacingMd

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 13)

                TextLabel {
                    width: parent.width
                    font.bold: true
                    elide: Text.ElideMiddle
                    text: root.previewRandom ? TranslationService.tr("wallpaper.randomPick", { name: root.randomPick?.name ?? "" })
                        : root.previewed?.name ?? TranslationService.tr("wallpaper.title")
                }

                TextLabel {
                    width: parent.width
                    size: "sm"
                    tone: "muted"
                    elide: Text.ElideMiddle
                    text: TranslationService.tr("wallpaper.count", { shown: root.shown.length, total: root.animatedTone ? EngineService.items.length : WallpaperService.images.length })
                        + (WallpaperService.thumbsPending > 0 ? ` · ${TranslationService.tr("wallpaper.thumbsPending", { count: WallpaperService.thumbsPending })}` : "")
                        + (WallpaperService.palettesPending > 0 ? ` · ${TranslationService.tr("wallpaper.palettesPending", { count: WallpaperService.palettesPending })}` : "")
                }
            }

            TextField {
                id: field

                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 16)
                focus: true
                icon: "search"
                maximumLength: 128
                placeholder: TranslationService.tr("wallpaper.search")
                error: root.error
                onEdited: root.error = ""
                onTextChanged: root.restart()
                onAccepted: root.applyAt(root.selected)
            }

            // Colour filter: every image, then one swatch per colour family.
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: ThemeService.spacingSm

                Repeater {
                    model: root.tones

                    Rectangle {
                        id: chip

                        required property string modelData
                        readonly property bool selected: root.tone === chip.modelData
                        readonly property var swatch: WallpaperService.swatches.find(s => s.tone === chip.modelData) ?? null

                        width: Math.round(ThemeService.textSize * 2)
                        height: width
                        radius: ThemeService.radius
                        color: chip.swatch === null ? ThemeService.surfaceElevated : chip.swatch.color
                        border.width: chip.selected ? 3 : chipMouse.containsMouse ? 2 : 1
                        border.color: chip.selected ? ThemeService.text : chipMouse.containsMouse ? ThemeService.borderFocused : ThemeService.border

                        Accessible.role: Accessible.RadioButton
                        Accessible.name: TranslationService.tr(`wallpaper.tone.${chip.modelData === "" ? "all" : chip.modelData}`)
                        Accessible.checked: chip.selected

                        Icon {
                            anchors.centerIn: parent
                            visible: chip.swatch === null
                            name: chip.modelData === "animated" ? "play" : "image"
                            size: "sm"
                            tone: chip.selected ? "primary" : "muted"
                        }

                        MouseArea {
                            id: chipMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.tone = chip.modelData
                        }
                    }
                }
            }
        }
    }

    // --- Carousel -------------------------------------------------------------
    Item {
        id: stage

        opacity: root.committing ? 0 : 1
        enabled: !root.committing
        anchors.verticalCenter: parent.verticalCenter

        Behavior on opacity {
            FadeAnimation {}
        }
        width: parent.width
        height: root.cardHeight

        // Clicks between the cards do not close the selector.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: wheel => root.move(wheel.angleDelta.y + wheel.angleDelta.x > 0 ? -1 : 1)
        }

        ListView {
            id: carousel

            anchors.fill: parent
            orientation: ListView.Horizontal
            spacing: ThemeService.spacing
            interactive: false
            model: root.cards
            currentIndex: root.entries.length > 0 ? root.middle : -1
            onModelChanged: Qt.callLater(root.recentre)
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (width - root.cardWidth) / 2
            preferredHighlightEnd: (width + root.cardWidth) / 2
            highlightMoveDuration: root.jumping ? 0 : ThemeService.durationNormal
            highlightResizeDuration: root.jumping ? 0 : ThemeService.durationNormal
            cacheBuffer: root.sideWidth * 4
            keyNavigationEnabled: false

            Accessible.role: Accessible.List
            Accessible.name: TranslationService.tr("wallpaper.title")

            delegate: WallpaperCard {
                image: modelData.random ? root.randomPick : modelData
                current: ListView.isCurrentItem
                animated: !root.jumping
                fullWidth: root.cardWidth
                fullHeight: root.cardHeight
                sideWidth: root.sideWidth
                onApplied: root.applyAt(index % root.entries.length, index)
                onPointed: root.point(modelData)
                onHoveredChanged: {
                    if (!hovered && root.hovered === modelData)
                        root.hovered = null;
                }
            }
        }

        TextLabel {
            anchors.centerIn: parent
            width: parent.width * 0.5
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            visible: carousel.count === 0
            text: TranslationService.tr(root.animatedTone ? "wallpaper.none" : WallpaperService.scanStatus === "ready"
                ? (WallpaperService.images.length === 0 ? "wallpaper.empty" : "wallpaper.none")
                : `wallpaper.scan.${WallpaperService.scanStatus}`, { folder: WallpaperService.folder })
        }
    }

    // --- Palette and state ------------------------------------------------------
    Column {
        opacity: root.committing ? 0 : 1

        Behavior on opacity {
            FadeAnimation {}
        }

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: stage.bottom
        anchors.topMargin: ThemeService.spacingXl
        spacing: ThemeService.spacingMd

        Surface {
            id: paletteBox

            anchors.horizontalCenter: parent.horizontalCenter
            width: paletteRow.implicitWidth + 2 * paletteBox.padding
            height: paletteRow.implicitHeight + 2 * paletteBox.padding
            visible: root.previewed !== null
            translucent: true
            bordered: true
            radius: ThemeService.radiusLg
            padding: ThemeService.spacingSm

            MouseArea {
                anchors.fill: parent
                anchors.margins: -paletteBox.padding
                acceptedButtons: Qt.AllButtons
            }

            Row {
                id: paletteRow

                spacing: ThemeService.spacingSm / 2

                Repeater {
                    model: root.shownPalette === null ? [] : ["color0", "color1", "color2", "color3", "color4", "color5", "color6", "color7",
                        "color8", "color9", "color10", "color11", "color12", "color13", "color14", "color15"]

                    Rectangle {
                        required property string modelData

                        width: Math.round(ThemeService.textSize * 1.6)
                        height: width
                        radius: ThemeService.radiusSm
                        color: root.shownPalette[modelData]
                    }
                }

                TextLabel {
                    visible: root.shownPalette === null
                    leftPadding: ThemeService.spacingSm
                    rightPadding: ThemeService.spacingSm
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr(root.previewed?.engine !== undefined && root.previewed.key === "" ? "wallpaper.engine.notYet"
                        : WallpaperService.palettesStatus === "ready" ? "wallpaper.palettePending" : "wallpaper.paletteUnavailable")
                }
            }
        }

        TextLabel {
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter
            size: "sm"
            tone: "muted"
            color: WallpaperService.applyError !== "" ? ThemeService.error : ThemeService.text
            style: Text.Outline
            styleColor: ThemeService.scrim
            text: WallpaperService.applying ? TranslationService.tr("wallpaper.applying")
                : WallpaperService.applyError !== "" ? TranslationService.tr(WallpaperService.applyError)
                : WallpaperService.status === "unavailable" ? TranslationService.tr("wallpaper.error.unavailable")
                : TranslationService.tr("wallpaper.keys")
        }
    }

    // An animated wallpaper takes a few seconds to load.
    TextLabel {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: ThemeService.spacingXl * 2
        opacity: root.committing && root.engineWanted ? 1 : 0
        visible: opacity > 0
        style: Text.Outline
        styleColor: ThemeService.scrim
        text: TranslationService.tr("wallpaper.engine.starting")

        Behavior on opacity {
            FadeAnimation {}
        }
    }
}
