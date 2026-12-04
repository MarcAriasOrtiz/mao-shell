pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.theme

// One setting (a field of settingsLogic.js): its name, description and the
// control for its kind. Every change goes to SettingsService.apply at once;
// a refused value shows why and is not saved. Text and numbers are applied
// with Enter or when the field loses the focus.
//
// Properties: field ({ path, kind, ... }).
FocusScope {
    id: root

    property var field: null
    readonly property string path: root.field?.path ?? ""
    readonly property var current: ConfigService.values && root.path !== "" ? SettingsService.value(root.path) : undefined
    property string error: ""

    function apply(value) {
        const key = SettingsService.apply(root.path, value);
        root.error = key === "" ? "" : TranslationService.tr(key);
        return key === "";
    }

    // Takes the focus, for opening on this field.
    function focusControl() {
        root.forceActiveFocus();
        (toggle.visible ? toggle : number.visible ? numberField : textField.visible ? textField : choices).forceActiveFocus();
    }

    implicitHeight: column.height + 2 * ThemeService.spacingMd
    width: parent?.width ?? 0
    height: implicitHeight

    Column {
        id: column

        x: 0
        y: ThemeService.spacingMd
        width: root.width
        spacing: ThemeService.spacingSm

        Item {
            width: parent.width
            height: Math.max(texts.height, toggle.visible ? toggle.height : 0)

            Column {
                id: texts

                anchors.left: parent.left
                anchors.right: toggle.visible ? toggle.left : parent.right
                anchors.rightMargin: ThemeService.spacingMd
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: TranslationService.tr(`settings.field.${root.path}.label`)
                }

                TextLabel {
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr(`settings.field.${root.path}.description`)
                }
            }

            Toggle {
                id: toggle

                visible: root.field?.kind === "toggle"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                checked: root.current === true
                onRequested: value => root.apply(value)
            }
        }

        // Choice: one row per option.
        Column {
            id: choices

            visible: root.field?.kind === "choice"
            width: Math.min(parent.width, 420)

            Repeater {
                model: root.field?.kind === "choice" ? root.field.options : []

                OptionRow {
                    id: option

                    required property string modelData

                    width: choices.width
                    text: TranslationService.tr(`settings.option.${root.path}.${option.modelData}`)
                    selected: root.current === option.modelData
                    onClicked: root.apply(option.modelData)
                }
            }
        }

        // Number: minus, value, plus.
        Row {
            id: number

            visible: root.field?.kind === "number"
            spacing: ThemeService.spacingSm

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "minus"
                iconSize: "normal"
                label: TranslationService.tr("settings.decrease")
                enabled: typeof root.current === "number" && root.current > (root.field?.min ?? 0)
                onClicked: root.apply(root.current - 1)
            }

            TextField {
                id: numberField

                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 5)
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                maximumLength: 4
                onAccepted: numberField.commit()
                onActiveFocusChanged: if (!numberField.activeFocus) numberField.commit()

                function commit() {
                    if (numberField.text !== String(root.current ?? ""))
                        root.apply(numberField.text);
                    numberField.text = Qt.binding(() => String(root.current ?? ""));
                }

                Component.onCompleted: numberField.text = Qt.binding(() => String(root.current ?? ""))
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "plus"
                iconSize: "normal"
                label: TranslationService.tr("settings.increase")
                enabled: typeof root.current === "number" && root.current < (root.field?.max ?? 0)
                onClicked: root.apply(root.current + 1)
            }
        }

        TextField {
            id: textField

            visible: root.field?.kind === "text"
            width: Math.min(parent.width, 420)
            label: TranslationService.tr(`settings.field.${root.path}.label`)
            placeholder: root.field?.kind === "text" ? TranslationService.tr(`settings.field.${root.path}.placeholder`) : ""
            maximumLength: root.field?.max ?? 100
            error: root.field?.kind === "text" ? root.error : ""
            onAccepted: textField.commit()
            onActiveFocusChanged: if (!textField.activeFocus) textField.commit()
            onEdited: root.error = ""

            function commit() {
                if (root.field?.kind !== "text" || textField.text === String(root.current ?? ""))
                    return;
                if (root.apply(textField.text))
                    textField.text = Qt.binding(() => String(root.current ?? ""));
            }

            Component.onCompleted: textField.text = Qt.binding(() => String(root.current ?? ""))
        }

        TextLabel {
            visible: root.error !== "" && root.field?.kind !== "text"
            width: parent.width
            wrapMode: Text.Wrap
            size: "sm"
            color: ThemeService.error
            text: root.error
        }
    }
}
