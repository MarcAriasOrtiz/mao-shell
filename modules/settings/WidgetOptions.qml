pragma ComponentBehavior: Bound

import QtQuick
import qs.components.controls
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.theme
import "../../services/config/barSettingsLogic.js" as BarLogic

// Settings → Widgets (user request 2026-12-07): the options of every widget
// placed on the bars, each under its name and bar, saved per widget
// through SettingsService.editWidget like the bars editor did. The option
// edit mode resizes (a widget's width) is left to edit mode. Widgets
// without options are not listed.
Column {
    id: root

    readonly property var bars: ConfigService.values.bars
    readonly property var widgets: BarLogic.EDGES.flatMap(edge => BarLogic.entries(root.bars, edge)
        .filter(e => e.known)
        .map(e => Object.assign({}, e, { edge: edge, options: e.options.filter(o => o.key !== e.size) }))
        .filter(e => e.options.length > 0))
    property string message: ""

    function run(edge: string, id: string, key: string, value: var) {
        const error = SettingsService.editWidget(edge, "option", id, { key: key, value: value });
        root.message = error === "" ? "" : TranslationService.tr(error);
    }

    spacing: ThemeService.spacingMd

    TextLabel {
        visible: root.widgets.length === 0
        tone: "muted"
        text: TranslationService.tr("settings.widgetOptions.none")
    }

    TextLabel {
        visible: root.message !== ""
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: root.message
    }

    Repeater {
        model: root.widgets

        Rectangle {
            id: card

            required property var modelData

            width: root.width
            height: cardColumn.height + 2 * ThemeService.spacingMd
            radius: ThemeService.radius
            color: ThemeService.surfaceElevated

            Column {
                id: cardColumn

                x: ThemeService.spacingMd
                y: ThemeService.spacingMd
                width: parent.width - 2 * ThemeService.spacingMd
                spacing: ThemeService.spacingSm

                TextLabel {
                    font.bold: true
                    text: TranslationService.tr("settings.widgetOptions.where", {
                        widget: TranslationService.tr(`settings.widget.${card.modelData.type}`),
                        bar: TranslationService.tr(`settings.widgets.bar.${card.modelData.edge}`).toLocaleLowerCase()
                    })
                }

                Repeater {
                    model: card.modelData.options

                    Item {
                        id: option

                        required property var modelData
                        readonly property var value: card.modelData.settings[option.modelData.key]
                        readonly property string title: TranslationService.tr(`settings.widget.${card.modelData.type}.${option.modelData.key}`)

                        function commit() {
                            const text = optionField.text;
                            if (text !== String(option.value))
                                root.run(card.modelData.edge, card.modelData.id, option.modelData.key, text);
                            optionField.text = Qt.binding(() => String(option.value));
                        }

                        width: cardColumn.width
                        height: Math.max(optionLabel.height, optionToggle.visible ? optionToggle.height : optionField.height)

                        TextLabel {
                            id: optionLabel

                            anchors.left: parent.left
                            anchors.right: optionToggle.visible ? optionToggle.left : optionField.left
                            anchors.rightMargin: ThemeService.spacingMd
                            anchors.verticalCenter: parent.verticalCenter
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
                            onRequested: value => root.run(card.modelData.edge, card.modelData.id, option.modelData.key, value)
                        }

                        TextField {
                            id: optionField

                            visible: option.modelData.kind !== "toggle"
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(ThemeService.textSize * (option.modelData.kind === "number" ? 6 : 10))
                            label: option.title
                            maximumLength: option.modelData.kind === "number" ? 5 : option.modelData.max
                            onAccepted: option.commit()
                            onActiveFocusChanged: if (!optionField.activeFocus && optionField.visible) option.commit()
                            Component.onCompleted: optionField.text = Qt.binding(() => String(option.value))
                        }
                    }
                }
            }
        }
    }
}
