pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.layout
import qs.services.theme

// Layout profiles in Settings → Bars (P4-021, COMPONENT_SPECS.md §6.4): save
// the bars as a new layout, and for each saved one apply, save the changes
// into it, rename (in place: Enter keeps the name, Escape cancels),
// duplicate and delete; restore the default layout. Everything goes through
// LayoutService, which asks before an unsaved layout would be lost and
// before deleting.
Column {
    id: root

    // The layout being renamed, or "".
    property string renaming: ""

    spacing: ThemeService.spacingSm

    function statusOf(p: var): string {
        if (!p.valid)
            return TranslationService.tr("layout.invalid");
        if (p.active)
            return TranslationService.tr(p.current ? "layout.active" : "layout.modified");
        // Apply is off for it: say why.
        return p.current ? TranslationService.tr("layout.shown") : "";
    }

    TextLabel {
        visible: LayoutService.unsaved
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("layout.unsaved")
    }

    // --- Save the current bars ---------------------------------------------------
    Item {
        width: parent.width
        height: Math.max(nameField.height, saveButton.height)

        TextField {
            id: nameField

            anchors.left: parent.left
            anchors.right: saveButton.left
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            placeholder: TranslationService.tr("layout.namePlaceholder")
            maximumLength: 60
            error: root.renaming === "" && LayoutService.error.startsWith("layout.error.") && LayoutService.error !== "layout.error.confirm"
                ? TranslationService.tr(LayoutService.error) : ""
            onAccepted: saveButton.clicked()
        }

        ActionButton {
            id: saveButton

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            emphasized: true
            text: TranslationService.tr("layout.save")
            onClicked: {
                if (LayoutService.save(nameField.text) === "")
                    nameField.text = "";
            }
        }
    }

    TextLabel {
        visible: LayoutService.profiles.length === 0
        width: parent.width
        tone: "muted"
        text: TranslationService.tr("layout.none")
    }

    // --- Saved layouts --------------------------------------------------------------
    Repeater {
        model: LayoutService.profiles

        delegate: Rectangle {
            id: row

            required property var modelData

            readonly property bool editing: root.renaming === row.modelData.name

            width: root.width
            height: Math.max(labels.implicitHeight, buttons.height, renameField.height) + 2 * ThemeService.spacingSm
            radius: ThemeService.radius
            color: row.modelData.active ? ThemeService.surfaceHovered : "transparent"
            border.width: 1
            border.color: ThemeService.border

            Accessible.role: Accessible.ListItem
            Accessible.name: `${row.modelData.name}, ${root.statusOf(row.modelData)}`

            Column {
                id: labels

                visible: !row.editing
                anchors.left: parent.left
                anchors.leftMargin: ThemeService.spacingMd
                anchors.right: buttons.left
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    width: parent.width
                    font.bold: row.modelData.active
                    text: row.modelData.name
                }

                TextLabel {
                    width: parent.width
                    size: "sm"
                    tone: "muted"
                    visible: text !== ""
                    text: root.statusOf(row.modelData)
                }
            }

            TextField {
                id: renameField

                visible: row.editing
                anchors.left: parent.left
                anchors.leftMargin: ThemeService.spacingSm
                anchors.right: buttons.left
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                label: TranslationService.tr("layout.rename")
                maximumLength: 60
                error: row.editing && LayoutService.error.startsWith("layout.error.") ? TranslationService.tr(LayoutService.error) : ""
                onAccepted: {
                    if (LayoutService.rename(row.modelData.name, renameField.text) === "")
                        root.renaming = "";
                }
                Keys.onEscapePressed: root.renaming = ""
            }

            Row {
                id: buttons

                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                spacing: ThemeService.spacingSm

                ActionButton {
                    visible: row.modelData.active && !row.modelData.current && row.modelData.valid
                    text: TranslationService.tr("layout.update")
                    onClicked: LayoutService.update(row.modelData.name)
                }

                ActionButton {
                    enabled: row.modelData.valid && !row.modelData.current
                    text: TranslationService.tr("layout.apply")
                    onClicked: LayoutService.requestApply(row.modelData.name)
                }

                IconButton {
                    icon: "edit"
                    iconSize: "md"
                    label: TranslationService.tr("layout.rename")
                    onClicked: {
                        root.renaming = row.editing ? "" : row.modelData.name;
                        if (root.renaming !== "") {
                            renameField.text = row.modelData.name;
                            renameField.forceActiveFocus();
                        }
                    }
                }

                IconButton {
                    icon: "clipboard"
                    iconSize: "md"
                    label: TranslationService.tr("layout.duplicate")
                    onClicked: LayoutService.duplicate(row.modelData.name)
                }

                IconButton {
                    icon: "trash"
                    iconSize: "md"
                    label: TranslationService.tr("layout.delete")
                    onClicked: LayoutService.requestDelete(row.modelData.name)
                }
            }
        }
    }

    ActionButton {
        text: TranslationService.tr("layout.restoreDefault")
        onClicked: LayoutService.requestDefault()
    }
}
