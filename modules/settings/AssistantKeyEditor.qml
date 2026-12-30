pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.inputs
import qs.components.text
import qs.services.assistant
import qs.services.config
import qs.services.theme

// The key of the assistant's backend and the check of the connection (P6-001,
// settings field kind "assistantKey"). The key goes from the field to the
// secret service (or its file) and the field is emptied: it is never shown nor saved in the
// settings.
Column {
    id: root

    property string error: ""
    readonly property string keyState: AssistantService.keyState
    readonly property string checked: AssistantService.modelsState

    spacing: ThemeService.spacingMd
    topPadding: ThemeService.spacingSm

    function save() {
        const key = AssistantService.setKey(field.text);
        root.error = key === "" ? "" : TranslationService.tr(key);
        if (key === "")
            field.clear();
    }

    Component.onCompleted: AssistantService.refresh()

    Connections {
        target: AssistantService

        function onUrlChanged() {
            field.clear();
            AssistantService.refresh();
        }
    }

    Note {
        text: root.keyState === "unknown" ? "" : TranslationService.tr(root.keyState === "missing" && !AssistantService.backend.needsKey ? "settings.assistant.key.notNeeded" : `settings.assistant.key.${root.keyState}`)
    }

    Note {
        text: AssistantService.keyPlace === "file" ? TranslationService.tr("settings.assistant.key.file") : ""
    }

    TextField {
        id: field

        width: parent.width
        secret: true
        maximumLength: 512
        icon: "lock"
        placeholder: TranslationService.tr("settings.assistant.key.placeholder")
        error: root.error !== "" ? root.error : AssistantService.keyError !== "" ? TranslationService.tr(AssistantService.keyError) : ""
        onEdited: root.error = ""
        onAccepted: root.save()
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        ActionButton {
            emphasized: enabled
            enabled: field.text !== ""
            busy: AssistantService.keyBusy
            text: TranslationService.tr("settings.assistant.key.save")
            onClicked: root.save()
        }

        ActionButton {
            visible: root.keyState === "set"
            text: TranslationService.tr("settings.assistant.key.forget")
            onClicked: AssistantService.clearKey()
        }

        ActionButton {
            busy: root.checked === "asking"
            text: TranslationService.tr("settings.assistant.check")
            onClicked: AssistantService.refreshModels()
        }
    }

    Note {
        text: root.checked === "" || root.checked === "asking" ? ""
            : root.checked !== "ok" ? TranslationService.tr(root.checked)
            : AssistantService.models.length === 0 ? TranslationService.tr("settings.assistant.noModels")
            : TranslationService.tr("settings.assistant.connected", { models: AssistantService.models.slice(0, 12).join(", ") })
    }

    component Note: TextLabel {
        width: root.width
        visible: text !== ""
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
    }
}
