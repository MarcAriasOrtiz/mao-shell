pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.layouts
import qs.components.panels
import qs.components.text
import qs.services.config
import qs.services.layout
import qs.services.theme
import "editLogic.js" as Logic
import "../../services/config/barSettingsLogic.js" as BarLogic

// Desktop Edit Mode's panel (P4-020), in the middle of the monitor where edit
// mode started: the selected widget's actions (size, hide, remove, settings),
// each bar's visibility and "add" (new types and the bar's hidden widgets),
// the undo of the last removal, and Done. It holds the keyboard: Tab and
// Shift+Tab select widgets, arrows move the selected one, Ctrl+arrow moves it
// to the bar on that side, Delete removes, H hides, + and - resize, Enter
// opens its settings, A adds to its bar, V changes its bar's visibility,
// Ctrl+Z undoes and Escape is Done (or closes the add list).
FocusScope {
    id: root

    readonly property var selected: EditModeService.selected
    readonly property var bars: ConfigService.values.bars ?? {}
    readonly property var row: root.selected === null ? null
        : BarLogic.entries(root.bars, root.selected.edge).find(w => w.id === root.selected.id) ?? null
    readonly property var size: root.selected === null ? null : BarLogic.sizeOption(root.selected.type)
    // The bar whose add list is open, or "".
    property string addEdge: ""

    width: Math.round(520 * ThemeService.uiScale)
    height: content.implicitHeight + 2 * ThemeService.spacingLg
    focus: true

    function widgetName(type: string): string {
        return TranslationService.tr(`settings.widget.${type}`);
    }

    function visibilityOf(edge: string): string {
        return root.bars[edge]?.visibility ?? "always";
    }

    // The add list of a bar: its hidden widgets, then the types that fit it.
    function addEntries(edge: string): var {
        if (edge === "")
            return [];
        const hidden = BarLogic.entries(root.bars, edge).filter(w => !w.enabled && w.known)
            .map(w => ({ kind: "show", id: w.id, type: w.type }));
        return hidden.concat(BarLogic.typesFor(edge).map(t => ({ kind: "add", id: "", type: t })));
    }

    function openAdd(edge: string) {
        root.addEdge = root.addEdge === edge ? "" : edge;
        if (root.addEdge !== "")
            addList.forceActiveFocus();
        else
            root.forceActiveFocus();
    }

    function activateAdd(index: int) {
        const entry = addList.model[index];
        if (entry === undefined)
            return;
        if (entry.kind === "show")
            EditModeService.unhide(root.addEdge, entry.id);
        else
            EditModeService.add(root.addEdge, entry.type);
        root.addEdge = "";
        root.forceActiveFocus();
    }

    Keys.onPressed: event => {
        const k = Logic.keyAction(event.key, (event.modifiers & Qt.ControlModifier) !== 0, (event.modifiers & Qt.ShiftModifier) !== 0, {
            tab: Qt.Key_Tab, backtab: Qt.Key_Backtab, left: Qt.Key_Left, right: Qt.Key_Right, up: Qt.Key_Up, down: Qt.Key_Down,
            del: Qt.Key_Delete, backspace: Qt.Key_Backspace, enter: Qt.Key_Enter, ret: Qt.Key_Return, plus: Qt.Key_Plus,
            minus: Qt.Key_Minus, equal: Qt.Key_Equal, h: Qt.Key_H, a: Qt.Key_A, v: Qt.Key_V, z: Qt.Key_Z, escape: Qt.Key_Escape
        });
        const edge = root.selected?.edge ?? "top";
        switch (k.action) {
        case "done":
            if (root.addEdge !== "") {
                root.addEdge = "";
                root.forceActiveFocus();
            } else {
                EditModeService.leave();
            }
            break;
        case "select":
            EditModeService.selectNext(k.arg);
            break;
        case "move":
            EditModeService.move(k.arg);
            break;
        case "bar":
            EditModeService.moveToBar(k.arg);
            break;
        case "undo":
            EditModeService.undo();
            break;
        case "remove":
            EditModeService.remove();
            break;
        case "settings":
            EditModeService.openSettings();
            break;
        case "resize":
            EditModeService.resize(k.arg);
            break;
        case "hide":
            EditModeService.hide();
            break;
        case "add":
            root.openAdd(edge);
            break;
        case "visibility":
            EditModeService.setVisibility(edge, Logic.nextVisibility(root.visibilityOf(edge)));
            break;
        default:
            return;
        }
        event.accepted = true;
    }

    Surface {
        anchors.fill: parent
        bordered: true
        radius: ThemeService.radiusLg

        // Clicks on the panel stay on it.
        MouseArea {
            anchors.fill: parent
            onClicked: root.forceActiveFocus()
        }
    }

    Column {
        id: content

        x: ThemeService.spacingLg
        y: ThemeService.spacingLg
        width: root.width - 2 * ThemeService.spacingLg
        spacing: ThemeService.spacingMd

        // --- Title and Done -------------------------------------------------
        Item {
            width: parent.width
            height: Math.max(title.height, done.height)

            Icon {
                id: titleIcon

                anchors.verticalCenter: parent.verticalCenter
                name: "edit"
                tone: "primary"
            }

            TextLabel {
                id: title

                anchors.left: titleIcon.right
                anchors.leftMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                size: "lg"
                font.bold: true
                text: TranslationService.tr("edit.title")
            }

            ActionButton {
                id: done

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                emphasized: true
                activeFocusOnTab: false
                text: TranslationService.tr("edit.done")
                onClicked: EditModeService.leave()
            }
        }

        TextLabel {
            width: parent.width
            wrapMode: Text.Wrap
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("edit.hint")
        }

        // --- Selected widget --------------------------------------------------
        Rectangle {
            width: parent.width
            height: selectedRow.height + 2 * ThemeService.spacing
            radius: ThemeService.radius
            color: ThemeService.surfaceHovered

            Item {
                id: selectedRow

                x: ThemeService.spacingMd
                width: parent.width - 2 * ThemeService.spacingMd
                height: Math.max(selectedName.implicitHeight, actions.height)
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    id: selectedName

                    anchors.left: parent.left
                    anchors.right: actions.left
                    anchors.rightMargin: ThemeService.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    tone: root.selected === null ? "muted" : "normal"
                    text: root.selected === null ? TranslationService.tr("edit.noneSelected")
                        : TranslationService.tr("edit.selected", { widget: root.widgetName(root.selected.type), bar: TranslationService.tr(`edit.bar.${root.selected.edge}`) })
                }

                Row {
                    id: actions

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: ThemeService.spacingSm
                    visible: root.selected !== null

                    IconButton {
                        visible: root.size !== null
                        icon: "minus"
                        iconSize: "md"
                        activeFocusOnTab: false
                        label: TranslationService.tr("edit.smaller")
                        onClicked: EditModeService.resize(-1)
                    }

                    TextLabel {
                        visible: root.size !== null
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.size === null ? "" : `${root.row?.settings?.[root.size.key] ?? ""} px`
                    }

                    IconButton {
                        visible: root.size !== null
                        icon: "plus"
                        iconSize: "md"
                        activeFocusOnTab: false
                        label: TranslationService.tr("edit.bigger")
                        onClicked: EditModeService.resize(1)
                    }

                    IconButton {
                        icon: "visibility"
                        iconSize: "md"
                        activeFocusOnTab: false
                        label: TranslationService.tr("edit.hide")
                        onClicked: EditModeService.hide()
                    }

                    IconButton {
                        icon: "trash"
                        iconSize: "md"
                        activeFocusOnTab: false
                        label: TranslationService.tr("edit.remove")
                        onClicked: EditModeService.remove()
                    }

                    IconButton {
                        icon: "settings"
                        iconSize: "md"
                        activeFocusOnTab: false
                        label: TranslationService.tr("edit.settings")
                        onClicked: EditModeService.openSettings()
                    }
                }
            }
        }

        // --- Bars ---------------------------------------------------------------
        Repeater {
            model: ["top", "bottom", "left", "right"]

            delegate: Item {
                id: barRow

                required property string modelData

                width: content.width
                height: Math.max(barName.implicitHeight, addButton.height)

                TextLabel {
                    id: barName

                    width: Math.round(110 * ThemeService.uiScale)
                    anchors.verticalCenter: parent.verticalCenter
                    text: TranslationService.tr(`edit.barName.${barRow.modelData}`)
                }

                Row {
                    anchors.left: barName.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: ThemeService.spacingSm

                    Repeater {
                        model: ["always", "autohide", "hidden"]

                        delegate: ActionButton {
                            id: modeButton

                            required property string modelData

                            activeFocusOnTab: false
                            emphasized: root.visibilityOf(barRow.modelData) === modeButton.modelData
                            text: TranslationService.tr(`edit.visibility.${modeButton.modelData}`)
                            onClicked: EditModeService.setVisibility(barRow.modelData, modeButton.modelData)
                        }
                    }
                }

                ActionButton {
                    id: addButton

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    activeFocusOnTab: false
                    emphasized: root.addEdge === barRow.modelData
                    text: TranslationService.tr("edit.add")
                    onClicked: root.openAdd(barRow.modelData)
                }
            }
        }

        // --- Add list -----------------------------------------------------------
        ScrollList {
            id: addList

            visible: root.addEdge !== ""
            width: parent.width
            height: visible ? Math.min(6, count) * Math.round(ThemeService.textSize * 2.4) : 0
            label: TranslationService.tr("edit.addTo", { bar: TranslationService.tr(`edit.bar.${root.addEdge || "top"}`) })
            model: root.addEntries(root.addEdge)
            onActivated: index => root.activateAdd(index)
            Keys.onEscapePressed: {
                root.addEdge = "";
                root.forceActiveFocus();
            }

            delegate: Item {
                id: entry

                required property var modelData
                required property int index

                width: ListView.view?.width ?? 0
                height: Math.round(ThemeService.textSize * 2.4)

                TextLabel {
                    x: ThemeService.spacingMd
                    anchors.verticalCenter: parent.verticalCenter
                    text: TranslationService.tr(entry.modelData.kind === "show" ? "edit.showHidden" : "edit.addType", { widget: root.widgetName(entry.modelData.type) })
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.activateAdd(entry.index)
                }
            }
        }

        // --- Undo and messages ---------------------------------------------------
        Item {
            width: parent.width
            height: visible ? Math.max(messageText.implicitHeight, undoButton.height) : 0
            visible: EditModeService.undoLabel !== "" || EditModeService.message !== ""

            Icon {
                id: messageIcon

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                name: EditModeService.message !== "" ? "warning" : "trash"
                tone: EditModeService.message !== "" ? "error" : "muted"
            }

            TextLabel {
                id: messageText

                anchors.left: messageIcon.right
                anchors.leftMargin: ThemeService.spacing
                anchors.right: undoButton.visible ? undoButton.left : parent.right
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                wrapMode: Text.Wrap
                text: EditModeService.message !== "" ? TranslationService.tr(EditModeService.message)
                    : EditModeService.undoLabel === "" ? ""
                    : TranslationService.tr("edit.removed", { widget: root.widgetName(EditModeService.undoLabel) })
            }

            ActionButton {
                id: undoButton

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: EditModeService.undoLabel !== ""
                activeFocusOnTab: false
                text: TranslationService.tr("edit.undo")
                onClicked: EditModeService.undo()
            }
        }
    }
}
