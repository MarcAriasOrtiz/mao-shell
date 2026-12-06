pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.inputs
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
// opens, each time the selection comes back to it and when the filter leaves
// it out. The panel closes once awww shows the image (done); when applying
// fails it stays open with the error. Escape or a click outside closes it.
FocusScope {
    id: root

    signal done

    property string tone: ""
    readonly property var shown: WallpaperService.filter(field.text, root.tone)
    // The image the random card will apply.
    property var randomPick: null
    readonly property var randomEntry: ({ random: true, path: "", key: "", name: "", rel: "" })
    readonly property var entries: root.shown.length > 0 ? [root.randomEntry].concat(root.shown) : []
    property var hovered: null
    // Where the pointer was at the last keyboard move: cards moving under a
    // still pointer do not take over the preview until the pointer moves.
    property point keyPointer: Qt.point(-1, -1)
    readonly property var previewedEntry: root.hovered ?? root.entries[carousel.currentIndex] ?? null
    readonly property bool previewRandom: root.previewedEntry?.random === true
    // The image itself (the pick for the random card).
    readonly property var previewed: root.previewRandom ? root.randomPick : root.previewedEntry
    readonly property var shownPalette: root.previewed === null ? null : WallpaperService.paletteOf(root.previewed.key)
    readonly property var tones: [""].concat(WallpaperService.swatches.map(s => s.tone))
    property string error: ""
    // The image this panel asked for, until awww shows it.
    property string requested: ""

    // Card geometry, from the monitor's size.
    readonly property real cardHeight: Math.round(Math.min(root.height * 0.42, root.width * 0.26))
    readonly property real cardWidth: Math.round(root.cardHeight * 1.45)
    readonly property real sideWidth: Math.round(root.cardHeight * 0.4)

    function reroll() {
        root.randomPick = WallpaperService.randomImage(field.text, root.tone);
    }

    function applyAt(index: int) {
        const entry = root.entries[index] ?? null;
        if (entry === null)
            return;
        carousel.currentIndex = index;
        const path = entry.random ? (root.randomPick?.path ?? "") : entry.path;
        const e = path === "" ? "wallpaper.error.notFound" : WallpaperService.apply(path);
        root.error = e === "" ? "" : TranslationService.tr(e);
        root.requested = e === "" ? path : "";
    }

    function move(step: int) {
        if (carousel.count > 0)
            carousel.currentIndex = Math.max(0, Math.min(carousel.count - 1, carousel.currentIndex + step));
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

    function cycleTone(step: int) {
        const i = root.tones.indexOf(root.tone);
        root.tone = root.tones[(Math.max(0, i) + step + root.tones.length) % root.tones.length];
    }

    // A new search or filter: the selection goes back to the start (the
    // first match when searching) and the pick must be among the matches.
    function restart() {
        carousel.currentIndex = root.shown.length === 0 ? -1 : field.text.trim() === "" && root.tone === "" ? 0 : 1;
        if (root.randomPick === null || !root.shown.some(i => i.path === root.randomPick.path))
            root.reroll();
    }

    onToneChanged: root.restart()
    onShownChanged: {
        if (root.randomPick === null || !root.shown.some(i => i.path === root.randomPick.path))
            root.reroll();
    }
    Component.onCompleted: root.reroll()

    Connections {
        target: WallpaperService

        function onWallpaperSet(path: string) {
            if (path === root.requested) {
                root.requested = "";
                root.done();
            }
        }
    }

    Keys.onPressed: event => {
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
            opacity: 0.45
        }
    }

    // --- Toolbar --------------------------------------------------------------
    Surface {
        id: toolbar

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
                    text: TranslationService.tr("wallpaper.count", { shown: root.shown.length, total: WallpaperService.images.length })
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
                onAccepted: root.applyAt(carousel.currentIndex)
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
                            name: "image"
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

        anchors.verticalCenter: parent.verticalCenter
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
            model: root.entries
            currentIndex: root.entries.length > 0 ? 0 : -1
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (width - root.cardWidth) / 2
            preferredHighlightEnd: (width + root.cardWidth) / 2
            highlightMoveDuration: ThemeService.durationNormal
            highlightResizeDuration: ThemeService.durationNormal
            cacheBuffer: root.sideWidth * 4
            keyNavigationEnabled: false
            onCurrentIndexChanged: {
                if (carousel.currentIndex === 0 && root.entries.length > 0)
                    root.reroll();
            }

            Accessible.role: Accessible.List
            Accessible.name: TranslationService.tr("wallpaper.title")

            delegate: WallpaperCard {
                image: modelData.random ? root.randomPick : modelData
                current: ListView.isCurrentItem
                fullWidth: root.cardWidth
                fullHeight: root.cardHeight
                sideWidth: root.sideWidth
                onApplied: root.applyAt(index)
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
            text: TranslationService.tr(WallpaperService.scanStatus === "ready"
                ? (WallpaperService.images.length === 0 ? "wallpaper.empty" : "wallpaper.none")
                : `wallpaper.scan.${WallpaperService.scanStatus}`, { folder: WallpaperService.folder })
        }
    }

    // --- Palette and state ------------------------------------------------------
    Column {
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
                    text: TranslationService.tr(WallpaperService.palettesStatus === "ready" ? "wallpaper.palettePending"
                        : WallpaperService.palettesStatus === "off" ? "wallpaper.paletteOff" : "wallpaper.paletteUnavailable")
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
}
