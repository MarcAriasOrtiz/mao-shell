pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.wallpaper

// The Wallust variants of the current wallpaper as cards (P5-014), shared by
// Settings → Appearance → Colours, the palettes widget's panel and its
// dashboard tile. Each card has the palette's background, some of its
// colours and its name in its text colour; the chosen one is outlined.
// Pointing at a card or focusing it previews it (PaletteService.preview),
// a click, Enter or Space chooses it (applied with Wallust, and on every
// wallpaper change).
//
// Properties: columns (cards per row), cardHeight; names: false leaves the
// names out (small tiles); error: the last refusal, translated.
Column {
    id: root

    property int columns: 3
    property real cardHeight: Math.round(ThemeService.textSize * 4.6)
    property bool names: true
    property string error: ""
    readonly property string chosen: PaletteService.style === "" ? "normal" : PaletteService.style
    readonly property real cardWidth: Math.floor((root.width - (root.columns - 1) * ThemeService.spacingSm) / root.columns)
    // The card being previewed, "" for none.
    property string previewed: ""

    function preview(id: string) {
        if (PaletteService.preview(id))
            root.previewed = id;
    }

    function endPreview(id: string) {
        if (root.previewed !== id)
            return;
        root.previewed = "";
        PaletteService.cancelPreview();
    }

    function choose(id: string) {
        root.previewed = "";
        const e = PaletteService.choose(id);
        root.error = e === "" ? "" : TranslationService.tr(e);
    }

    spacing: ThemeService.spacingSm

    Component.onDestruction: {
        if (root.previewed !== "")
            PaletteService.cancelPreview();
    }

    TextLabel {
        visible: PaletteService.status !== "ready"
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: PaletteService.status === "ready" ? "" : TranslationService.tr(`settings.palettes.status.${PaletteService.status}`)
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: PaletteService.variants

            Item {
                id: card

                required property var modelData
                readonly property string paletteId: card.modelData.id
                readonly property var colours: card.modelData.palette
                readonly property string name: TranslationService.tr(`settings.palettes.variant.${card.paletteId}`)
                readonly property bool selected: root.chosen === card.paletteId
                readonly property bool made: card.colours !== null

                width: root.cardWidth
                height: root.cardHeight
                activeFocusOnTab: true
                opacity: card.made ? 1 : 0.5

                Accessible.role: Accessible.RadioButton
                Accessible.name: card.name
                Accessible.checkable: true
                Accessible.checked: card.selected
                Accessible.onPressAction: root.choose(card.paletteId)

                Keys.onReturnPressed: root.choose(card.paletteId)
                Keys.onEnterPressed: root.choose(card.paletteId)
                Keys.onSpacePressed: root.choose(card.paletteId)
                onActiveFocusChanged: {
                    if (card.activeFocus && card.made)
                        root.preview(card.paletteId);
                    else if (!card.activeFocus)
                        root.endPreview(card.paletteId);
                }

                Rectangle {
                    id: face

                    anchors.fill: parent
                    radius: ThemeService.radius
                    color: card.colours?.background ?? ThemeService.surfaceElevated
                    border.width: card.selected ? 2 : 1
                    border.color: card.selected ? ThemeService.primary : ThemeService.border
                }

                FocusRing {
                    shown: card.activeFocus
                    radius: face.radius
                }

                // Its accents, as many as fit.
                Row {
                    id: swatches

                    readonly property real dot: Math.max(6, Math.min(Math.round(ThemeService.textSize * 0.95), Math.floor((card.width - 2 * ThemeService.spacingSm) / 9)))

                    x: Math.round((card.width - swatches.width) / 2)
                    y: root.names ? ThemeService.spacingSm + 2 : Math.round((card.height - swatches.height) / 2)
                    spacing: Math.round(swatches.dot / 4)

                    Repeater {
                        model: [1, 2, 3, 4, 5, 6, 9, 12]

                        Rectangle {
                            required property int modelData

                            width: swatches.dot
                            height: swatches.dot
                            radius: swatches.dot / 2
                            color: card.colours?.[`color${modelData}`] ?? ThemeService.surfaceHovered
                        }
                    }
                }

                TextLabel {
                    visible: root.names
                    anchors.left: parent.left
                    anchors.right: check.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: ThemeService.spacingMd
                    anchors.rightMargin: ThemeService.spacingSm
                    anchors.bottomMargin: ThemeService.spacingSm
                    elide: Text.ElideRight
                    size: "sm"
                    color: card.colours?.foreground ?? ThemeService.textMuted
                    text: card.name
                }

                // A dot in its text colour marks the chosen one.
                Rectangle {
                    id: check

                    visible: card.selected
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: ThemeService.spacingMd
                    width: 8
                    height: 8
                    radius: 4
                    color: card.colours?.foreground ?? ThemeService.primary
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: card.made ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onEntered: {
                        if (card.made)
                            root.preview(card.paletteId);
                    }
                    onExited: root.endPreview(card.paletteId)
                    onClicked: {
                        if (card.made)
                            root.choose(card.paletteId);
                    }
                }
            }
        }
    }

    TextLabel {
        visible: root.error !== ""
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        color: ThemeService.error
        text: root.error
    }
}
