pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import "../../services/hyprland/keyboardLogic.js" as Keyboard

// Chooses the keyboard layouts mao-shell applies (P5-029, settings field
// kind "keyboards"): the chosen ones in order, each with move up, move down
// and remove; a search of xkb's layouts and variants to add more, up to
// four; and a drawing of the keyboard of the layout pointed at, or of the
// first chosen one. Only asks: the owner saves `requested(list)`.
Column {
    id: root

    // [{ layout, variant }].
    property var value: []
    property string label: ""
    // The layout drawn: the one pointed at, else the first chosen one, else
    // Hyprland's current one.
    property var pointed: null
    readonly property var drawn: root.pointed ?? root.value[0]
        ?? (KeyboardLayoutService.layouts[KeyboardLayoutService.index] ? { layout: KeyboardLayoutService.layouts[KeyboardLayoutService.index].code, variant: KeyboardLayoutService.layouts[KeyboardLayoutService.index].variant } : null)
    readonly property var matches: query.text.trim() === "" ? []
        : Keyboard.search(KeyboardLayoutService.catalog, query.text, 40).filter(c => !root.value.some(v => v.layout === c.layout && v.variant === c.variant)).slice(0, 8)

    signal requested(var list)

    function nameOf(e: var): string {
        return e ? KeyboardLayoutService.nameOf(e.layout, e.variant) : "";
    }

    function moveLayout(index: int, by: int) {
        const list = root.value.slice();
        list.splice(index + by, 0, list.splice(index, 1)[0]);
        root.requested(list);
    }

    spacing: ThemeService.spacingSm

    TextLabel {
        visible: root.value.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.keyboard.none", { layouts: KeyboardLayoutService.layouts.map(l => l.label).join(", ") || "—" })
    }

    Repeater {
        model: root.value

        Row {
            id: chosen

            required property var modelData
            required property int index
            readonly property string name: root.nameOf(chosen.modelData)

            spacing: ThemeService.spacingSm

            HoverHandler {
                onHoveredChanged: root.pointed = hovered ? chosen.modelData : null
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 2.5)
                mono: true
                tone: "muted"
                text: chosen.modelData.layout.toUpperCase()
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 16)
                elide: Text.ElideRight
                text: chosen.name
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-up"
                iconSize: "normal"
                enabled: chosen.index > 0
                label: `${TranslationService.tr("settings.widgets.up")}: ${chosen.name}`
                onClicked: root.moveLayout(chosen.index, -1)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-down"
                iconSize: "normal"
                enabled: chosen.index < root.value.length - 1
                label: `${TranslationService.tr("settings.widgets.down")}: ${chosen.name}`
                onClicked: root.moveLayout(chosen.index, 1)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "close"
                iconSize: "normal"
                label: `${TranslationService.tr("settings.apps.remove")}: ${chosen.name}`
                onClicked: {
                    root.pointed = null;
                    root.requested(root.value.filter((_, i) => i !== chosen.index));
                }
            }
        }
    }

    TextField {
        id: query

        visible: root.value.length < Keyboard.MAX_LAYOUTS
        width: Math.min(parent.width, 360)
        icon: "search"
        label: root.label
        placeholder: TranslationService.tr("settings.keyboard.search")
    }

    TextLabel {
        visible: root.value.length >= Keyboard.MAX_LAYOUTS
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.keyboard.full", { max: Keyboard.MAX_LAYOUTS })
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.matches

            ActionButton {
                id: match

                required property var modelData

                text: `+ ${match.modelData.name}`
                onClicked: {
                    root.pointed = null;
                    root.requested(root.value.concat([{ layout: match.modelData.layout, variant: match.modelData.variant }]));
                    query.text = "";
                }

                HoverHandler {
                    onHoveredChanged: root.pointed = hovered ? match.modelData : null
                }
            }
        }
    }

    // The drawing of the layout pointed at (or the first chosen one).
    Rectangle {
        visible: root.drawn !== null
        width: Math.min(parent.width, Math.round(ThemeService.textSize * 46))
        height: drawingColumn.height + 2 * ThemeService.spacingMd
        radius: ThemeService.radius
        color: ThemeService.surfaceElevated

        Column {
            id: drawingColumn

            x: ThemeService.spacingMd
            y: ThemeService.spacingMd
            width: parent.width - 2 * ThemeService.spacingMd
            spacing: ThemeService.spacingSm

            TextLabel {
                width: parent.width
                elide: Text.ElideRight
                font.bold: true
                text: root.nameOf(root.drawn)
            }

            KeyboardDrawing {
                id: drawing

                width: parent.width
                layout: root.drawn?.layout ?? ""
                variant: root.drawn?.variant ?? ""
            }

            TextLabel {
                visible: !drawing.available
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.keyboard.noDrawing")
            }
        }
    }
}
