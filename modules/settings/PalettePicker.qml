pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.wallpaper

// The palette chooser of the settings window (P5-014, settings field kind
// "palettes"): the Wallust variants of the current wallpaper and the user's
// own palettes as cards with their colours. Pointing at a card or giving it
// the focus previews it (PaletteService.preview); a click, Enter or Space
// chooses it (applied with Wallust, and on every wallpaper change). Below,
// the chosen palette can be saved as one of the user's own; the user's own
// can be renamed, deleted and their colours edited (contrast checked before
// saving).
Column {
    id: root

    // The chosen palette: palette.style, Normal for "".
    readonly property string chosen: PaletteService.style === "" ? "normal" : PaletteService.style
    readonly property var chosenCustom: PaletteService.customs.find(p => p.id === root.chosen) ?? null
    readonly property string chosenName: root.nameOf(root.chosen)
    property string message: ""
    property bool messageOk: false
    property bool editing: false
    // The card being previewed, "" for none.
    property string previewed: ""
    readonly property real cardWidth: Math.round(ThemeService.textSize * 10.5)
    readonly property real cardHeight: Math.round(ThemeService.textSize * 5.2)
    readonly property var editKeys: ["background", "foreground"].concat(Array.from({ length: 16 }, (_, i) => `color${i}`))

    function nameOf(id: string): string {
        const custom = PaletteService.customs.find(p => p.id === id);
        return custom ? custom.name : TranslationService.tr(`settings.palettes.variant.${id}`);
    }

    function say(key: string, ok: bool, args: var) {
        root.message = key === "" ? "" : TranslationService.tr(key, args ?? {});
        root.messageOk = ok;
    }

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
        root.editing = false;
        const e = PaletteService.choose(id);
        root.say(e, false);
    }

    spacing: ThemeService.spacingMd

    Component.onDestruction: {
        if (root.previewed !== "")
            PaletteService.cancelPreview();
    }

    // One palette: its background with its colours, its name in its text
    // colour; the chosen one is outlined.
    component PaletteCard: Item {
        id: card

        required property string paletteId
        required property var colours
        required property string name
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

        Row {
            x: ThemeService.spacingMd
            y: ThemeService.spacingMd
            spacing: Math.round(ThemeService.spacingSm / 2)

            Repeater {
                model: [1, 2, 3, 4, 5, 6, 9, 12]

                Rectangle {
                    required property int modelData

                    width: Math.round(root.cardWidth / 11)
                    height: width
                    radius: width / 2
                    color: card.colours?.[`color${modelData}`] ?? ThemeService.surfaceHovered
                }
            }
        }

        TextLabel {
            anchors.left: parent.left
            anchors.right: check.visible ? check.left : parent.right
            anchors.bottom: parent.bottom
            anchors.margins: ThemeService.spacingMd
            elide: Text.ElideRight
            color: card.colours?.foreground ?? ThemeService.textMuted
            text: card.name
        }

        // A dot in its text colour marks the chosen one.
        Rectangle {
            id: check

            visible: card.selected
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: ThemeService.spacingMd + 3
            width: 10
            height: 10
            radius: 5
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

    TextLabel {
        visible: PaletteService.status !== "ready"
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr(`settings.palettes.status.${PaletteService.status}`)
    }

    TextLabel {
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.palettes.wallust")
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: PaletteService.variants

            PaletteCard {
                required property var modelData

                paletteId: modelData.id
                colours: modelData.palette
                name: TranslationService.tr(`settings.palettes.variant.${modelData.id}`)
            }
        }
    }

    TextLabel {
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.palettes.mine")
    }

    TextLabel {
        visible: PaletteService.customs.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.palettes.none")
    }

    Flow {
        visible: PaletteService.customs.length > 0
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: PaletteService.customs

            PaletteCard {
                required property var modelData

                paletteId: modelData.id
                colours: modelData
                name: modelData.name
            }
        }
    }

    // What can be done with the chosen palette.
    Rectangle {
        width: parent.width
        height: actions.height + 2 * ThemeService.spacingMd
        radius: ThemeService.radius
        color: ThemeService.surfaceElevated

        Column {
            id: actions

            x: ThemeService.spacingMd
            y: ThemeService.spacingMd
            width: parent.width - 2 * ThemeService.spacingMd
            spacing: ThemeService.spacingSm

            TextLabel {
                font.bold: true
                text: TranslationService.tr("settings.palettes.chosen", { name: root.chosenName })
            }

            // Save the chosen one as a palette of the user's own.
            Row {
                spacing: ThemeService.spacingSm

                TextField {
                    id: newName

                    width: Math.min(actions.width - saveAs.width - ThemeService.spacingSm, 320)
                    placeholder: TranslationService.tr("settings.palettes.namePlaceholder")
                    label: TranslationService.tr("settings.palettes.name")
                    maximumLength: 40
                    onAccepted: saveAs.clicked()
                    onEdited: root.say("", false)
                }

                ActionButton {
                    id: saveAs

                    anchors.verticalCenter: newName.verticalCenter
                    text: TranslationService.tr("settings.palettes.saveAs")
                    enabled: PaletteService.variant(root.chosen) !== null
                    onClicked: {
                        const r = PaletteService.create(root.chosen, newName.text);
                        if (r.error !== "") {
                            root.say(r.error, false);
                            return;
                        }
                        newName.text = "";
                        root.choose(r.id);
                        root.say("settings.palettes.created", true);
                    }
                }
            }

            // The user's own: rename, edit, delete.
            Row {
                visible: root.chosenCustom !== null
                spacing: ThemeService.spacingSm

                TextField {
                    id: renameField

                    width: Math.min(actions.width - renameButton.width - editButton.width - deleteButton.width - 3 * ThemeService.spacingSm, 320)
                    text: root.chosenCustom?.name ?? ""
                    label: TranslationService.tr("settings.palettes.name")
                    maximumLength: 40
                    onAccepted: renameButton.clicked()
                    onEdited: root.say("", false)
                }

                ActionButton {
                    id: renameButton

                    anchors.verticalCenter: renameField.verticalCenter
                    text: TranslationService.tr("settings.palettes.rename")
                    onClicked: {
                        const r = PaletteService.rename(root.chosen, renameField.text);
                        root.say(r.error === "" ? "settings.palettes.renamed" : r.error, r.error === "");
                    }
                }

                ActionButton {
                    id: editButton

                    anchors.verticalCenter: renameField.verticalCenter
                    text: TranslationService.tr(root.editing ? "settings.palettes.closeEditor" : "settings.palettes.edit")
                    onClicked: root.editing = !root.editing
                }

                ActionButton {
                    id: deleteButton

                    anchors.verticalCenter: renameField.verticalCenter
                    destructive: true
                    text: TranslationService.tr("settings.palettes.delete")
                    onClicked: {
                        root.editing = false;
                        const r = PaletteService.remove(root.chosen);
                        root.say(r.error === "" ? "settings.palettes.deleted" : r.error, r.error === "");
                    }
                }
            }

            // The colours of the chosen palette of the user's own.
            Column {
                id: editor

                visible: root.editing && root.chosenCustom !== null
                width: parent.width
                spacing: ThemeService.spacingSm

                property var values: ({})

                function reset() {
                    const v = {};
                    for (const k of root.editKeys)
                        v[k] = root.chosenCustom?.[k] ?? "";
                    editor.values = v;
                }

                onVisibleChanged: {
                    if (editor.visible)
                        editor.reset();
                }

                Connections {
                    target: root

                    function onChosenChanged() {
                        root.editing = false;
                    }
                }

                TextLabel {
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr("settings.palettes.editHint")
                }

                Flow {
                    width: parent.width
                    spacing: ThemeService.spacingSm

                    Repeater {
                        model: root.editKeys

                        Row {
                            id: colourRow

                            required property string modelData
                            readonly property string value: editor.values[colourRow.modelData] ?? ""

                            spacing: ThemeService.spacingSm

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.round(ThemeService.textSize * 2)
                                height: width
                                radius: ThemeService.radiusSm
                                color: /^#[0-9A-Fa-f]{6}$/.test(colourRow.value) ? colourRow.value : "transparent"
                                border.width: 1
                                border.color: ThemeService.border
                            }

                            TextField {
                                width: Math.round(ThemeService.textSize * 9)
                                label: TranslationService.tr(`settings.palettes.colour.${colourRow.modelData}`)
                                placeholder: colourRow.modelData
                                text: colourRow.value
                                maximumLength: 7
                                onEdited: {
                                    const v = Object.assign({}, editor.values);
                                    v[colourRow.modelData] = text.trim();
                                    editor.values = v;
                                    root.say("", false);
                                }
                            }
                        }
                    }
                }

                Row {
                    spacing: ThemeService.spacingSm

                    ActionButton {
                        emphasized: true
                        text: TranslationService.tr("settings.palettes.saveColours")
                        onClicked: {
                            const r = PaletteService.edit(root.chosen, editor.values);
                            if (r.error === "palettes.error.contrast") {
                                const what = r.problems.map(p => TranslationService.tr(`settings.palettes.problem.${p.what}`, { ratio: p.ratio, min: p.min })).join(" ");
                                root.message = `${TranslationService.tr(r.error)}. ${what}`;
                                root.messageOk = false;
                                return;
                            }
                            root.say(r.error === "" ? "settings.palettes.saved" : r.error, r.error === "");
                        }
                    }

                    ActionButton {
                        text: TranslationService.tr("settings.palettes.undo")
                        onClicked: {
                            editor.reset();
                            root.say("", false);
                        }
                    }
                }
            }

            TextLabel {
                visible: root.message !== ""
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                color: root.messageOk ? ThemeService.success : ThemeService.error
                text: root.message
            }
        }
    }
}
