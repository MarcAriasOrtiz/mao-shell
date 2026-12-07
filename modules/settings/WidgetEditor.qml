pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.theme

// The widget editor of one bar (P4-028, COMPONENT_SPECS.md §9): its widgets
// by section, each with up and down (which also cross into the next section),
// show, remove and, once chosen, its options and the other bars it fits.
// Below, the types that fit the bar, to add one at the end. Every change goes
// through SettingsService.editWidget and is saved at once; the bars follow
// live on every monitor.
//
// Properties: edge ("top", "bottom", "left" or "right").
Column {
    id: root

    property string edge: "top"
    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property var rows: ConfigService.values && SettingsService.barWidgets(root.edge)
    property string selected: ""
    property string message: ""
    // "<id>/<control>" to focus again once the rows are rebuilt after a change.
    property string refocus: ""

    function run(op: string, id: string, arg: var, control: string): bool {
        root.refocus = control === "" ? "" : `${id}/${control}`;
        const error = SettingsService.editWidget(root.edge, op, id, arg);
        root.message = error === "" ? "" : TranslationService.tr(error);
        return error === "";
    }

    function sectionTitle(section: string): string {
        return TranslationService.tr(`settings.widgets.section.${root.vertical ? "vertical." : ""}${section}`);
    }

    spacing: ThemeService.spacingSm

    Repeater {
        model: ["start", "center", "end"]

        Column {
            id: part

            required property string modelData
            readonly property var items: root.rows.filter(r => r.section === part.modelData)

            width: root.width
            spacing: ThemeService.spacingSm

            TextLabel {
                topPadding: ThemeService.spacingSm
                size: "sm"
                font.bold: true
                tone: "muted"
                text: root.sectionTitle(part.modelData)
            }

            TextLabel {
                visible: part.items.length === 0
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.widgets.empty")
            }

            Repeater {
                model: part.items

                WidgetRow {
                    required property var modelData

                    width: part.width
                    entry: modelData
                }
            }
        }
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm
        topPadding: ThemeService.spacingSm

        TextLabel {
            height: addButtonHeight.height
            verticalAlignment: Text.AlignVCenter
            size: "sm"
            tone: "muted"
            text: TranslationService.tr("settings.widgets.add")
        }

        Repeater {
            model: SettingsService.widgetTypes(root.edge)

            ActionButton {
                id: addButton

                required property string modelData

                text: TranslationService.tr(`settings.widget.${addButton.modelData}`)
                onClicked: root.run("add", addButton.modelData, null, "")
            }
        }
    }

    // Height of a button, to align the "add" label with them.
    ActionButton {
        id: addButtonHeight

        visible: false
        text: "x"
    }

    TextLabel {
        visible: root.message !== ""
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        color: ThemeService.error
        text: root.message
    }

    // One widget of the bar.
    component WidgetRow: Rectangle {
        id: row

        property var entry: ({})
        readonly property int position: root.rows.findIndex(r => r.id === row.entry.id)
        readonly property bool open: root.selected === row.entry.id
        readonly property string name: row.entry.known ? TranslationService.tr(`settings.widget.${row.entry.type}`) : row.entry.type

        height: rowColumn.height + 2 * ThemeService.spacingSm
        radius: ThemeService.radius
        color: row.open || pointer.containsMouse ? ThemeService.surfaceHovered : ThemeService.surfaceElevated
        border.width: row.open ? 2 : 0
        border.color: ThemeService.primary

        function focusAgain(control: string, item: Item) {
            if (root.refocus === `${row.entry.id}/${control}`) {
                root.refocus = "";
                item.forceActiveFocus();
            }
        }

        Column {
            id: rowColumn

            x: ThemeService.spacingMd
            y: ThemeService.spacingSm
            width: parent.width - 2 * ThemeService.spacingMd
            spacing: ThemeService.spacingSm

            Item {
                width: parent.width
                height: Math.max(nameArea.height, controls.height)

                Item {
                    id: nameArea

                    anchors.left: parent.left
                    anchors.right: controls.left
                    anchors.rightMargin: ThemeService.spacingMd
                    anchors.verticalCenter: parent.verticalCenter
                    height: nameLabel.height + 2 * ThemeService.spacingSm
                    activeFocusOnTab: true

                    Accessible.role: Accessible.Button
                    Accessible.name: row.name
                    Accessible.onPressAction: root.selected = row.open ? "" : row.entry.id

                    Keys.onReturnPressed: root.selected = row.open ? "" : row.entry.id
                    Keys.onEnterPressed: root.selected = row.open ? "" : row.entry.id
                    Keys.onSpacePressed: root.selected = row.open ? "" : row.entry.id

                    FocusRing {
                        shown: nameArea.activeFocus
                        radius: ThemeService.radius
                    }

                    TextLabel {
                        id: nameLabel

                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        elide: Text.ElideRight
                        font.bold: row.open
                        tone: row.entry.enabled ? "normal" : "muted"
                        text: row.entry.enabled ? row.name : `${row.name} · ${TranslationService.tr("settings.widgets.hidden")}`
                    }

                    MouseArea {
                        id: pointer

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selected = row.open ? "" : row.entry.id;
                            root.message = "";
                        }
                    }
                }

                Row {
                    id: controls

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: ThemeService.spacingSm

                    IconButton {
                        id: up

                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.entry.known
                        icon: "chevron-up"
                        iconSize: "normal"
                        label: `${TranslationService.tr("settings.widgets.up")}: ${row.name}`
                        enabled: row.position > 0 || row.entry.section !== "start"
                        onClicked: root.run("move", row.entry.id, -1, "up")
                        Component.onCompleted: row.focusAgain("up", up)
                    }

                    IconButton {
                        id: down

                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.entry.known
                        icon: "chevron-down"
                        iconSize: "normal"
                        label: `${TranslationService.tr("settings.widgets.down")}: ${row.name}`
                        enabled: row.position < root.rows.length - 1 || row.entry.section !== "end"
                        onClicked: root.run("move", row.entry.id, 1, "down")
                        Component.onCompleted: row.focusAgain("down", down)
                    }

                    Toggle {
                        id: shown

                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.entry.known
                        label: `${TranslationService.tr("settings.widgets.shown")}: ${row.name}`
                        checked: row.entry.enabled
                        onRequested: value => root.run("shown", row.entry.id, value, "shown")
                        Component.onCompleted: row.focusAgain("shown", shown)
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "trash"
                        iconSize: "normal"
                        label: `${TranslationService.tr("settings.widgets.remove")}: ${row.name}`
                        onClicked: root.run("remove", row.entry.id, null, "")
                    }
                }
            }

            TextLabel {
                visible: row.open && !row.entry.known
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.widgets.unknown")
            }

            // Options of the chosen widget.
            Repeater {
                model: row.open ? row.entry.options : []

                Item {
                    id: option

                    required property var modelData
                    readonly property var value: row.entry.settings[option.modelData.key]
                    readonly property string title: TranslationService.tr(`settings.widget.${row.entry.type}.${option.modelData.key}`)

                    function commit() {
                        const text = optionField.text;
                        if (text !== String(option.value))
                            root.run("option", row.entry.id, { key: option.modelData.key, value: text }, "");
                        optionField.text = Qt.binding(() => String(option.value));
                    }

                    readonly property bool apps: option.modelData.kind === "apps"

                    width: rowColumn.width
                    height: option.apps ? optionLabel.height + ThemeService.spacingSm + picker.height
                        : Math.max(optionLabel.height, optionToggle.visible ? optionToggle.height : optionField.height)

                    TextLabel {
                        id: optionLabel

                        anchors.left: parent.left
                        anchors.right: option.apps ? parent.right : optionToggle.visible ? optionToggle.left : optionField.left
                        anchors.rightMargin: option.apps ? 0 : ThemeService.spacingMd
                        anchors.verticalCenter: option.apps ? undefined : parent.verticalCenter
                        anchors.top: option.apps ? parent.top : undefined
                        wrapMode: Text.Wrap
                        text: option.title
                    }

                    Toggle {
                        id: optionToggle

                        visible: option.modelData.kind === "toggle"
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        label: option.title
                        checked: option.value === true
                        onRequested: value => root.run("option", row.entry.id, { key: option.modelData.key, value: value }, "")
                    }

                    TextField {
                        id: optionField

                        visible: option.modelData.kind !== "toggle" && !option.apps
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(ThemeService.textSize * (option.modelData.kind === "number" ? 6 : 10))
                        label: option.title
                        maximumLength: option.modelData.kind === "number" ? 5 : option.modelData.max
                        onAccepted: option.commit()
                        onActiveFocusChanged: if (!optionField.activeFocus && optionField.visible) option.commit()
                        Component.onCompleted: optionField.text = Qt.binding(() => String(option.value))
                    }

                    // A list of applications (kind "apps").
                    AppPicker {
                        id: picker

                        visible: option.apps
                        anchors.top: optionLabel.bottom
                        anchors.topMargin: ThemeService.spacingSm
                        width: parent.width
                        value: option.apps ? (option.value ?? []) : []
                        max: option.modelData.max ?? 12
                        label: option.title
                        onRequested: list => root.run("option", row.entry.id, { key: option.modelData.key, value: list }, "")
                    }
                }
            }

            // Other bars the chosen widget fits.
            Flow {
                visible: row.open && row.entry.known
                width: parent.width
                spacing: ThemeService.spacingSm

                TextLabel {
                    height: addButtonHeight.height
                    verticalAlignment: Text.AlignVCenter
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr("settings.widgets.moveTo")
                }

                Repeater {
                    model: row.open ? ["top", "bottom", "left", "right"].filter(e => e !== root.edge && SettingsService.widgetTypes(e).includes(row.entry.type)) : []

                    ActionButton {
                        id: target

                        required property string modelData

                        text: TranslationService.tr(`settings.widgets.bar.${target.modelData}`)
                        onClicked: root.run("bar", row.entry.id, target.modelData, "")
                    }
                }
            }
        }
    }
}
