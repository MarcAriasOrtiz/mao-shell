pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.applications
import qs.services.audio
import qs.services.bluetooth
import qs.services.config
import qs.services.theme
import "../../components/icons/iconLogic.js" as Icons
import "../../services/applications/actionLogic.js" as Logic

// The user's own launcher actions (P5-019, settings field kind "actions"):
// the list, each with edit, move up, move down and remove, and "New
// action"; the action being edited below: name, keyword, description, ask
// first, global shortcut, icon, and its steps in order (move, remove) with a
// way to add one of each type: an application, a mao-shell action, a
// command or a file, folder or address. Only asks: the owner saves
// `requested(list)` and updates `value`.
Column {
    id: root

    property var value: []
    property string label: ""
    // The action being edited (index), or -1.
    property int selected: -1
    readonly property var current: root.selected >= 0 ? root.value[root.selected] ?? null : null
    // The type of step being added.
    property string stepType: "app"
    property string stepError: ""
    property string keywordError: ""

    signal requested(var list)

    spacing: ThemeService.spacingMd

    function update(changes: var) {
        if (root.current === null)
            return;
        const list = root.value.slice();
        list[root.selected] = Object.assign({}, root.current, changes);
        root.requested(list);
    }

    function moveAction(index: int, by: int) {
        const list = root.value.slice();
        list.splice(index + by, 0, list.splice(index, 1)[0]);
        if (root.selected === index)
            root.selected = index + by;
        else if (root.selected === index + by)
            root.selected = index;
        root.requested(list);
    }

    function addAction() {
        const name = TranslationService.tr("settings.actions.newName");
        const keyword = Logic.keywordFor(name, root.value.map(a => a.keyword));
        root.requested(root.value.concat([{ name: name, keyword: keyword, description: "", icon: "sparkles", confirm: true, shortcut: false, steps: [] }]));
        root.selected = root.value.length;
    }

    function addStep(step: var) {
        root.update({ steps: (root.current?.steps ?? []).concat([step]) });
        stepInput.text = "";
        root.stepError = "";
    }

    function moveStep(index: int, by: int) {
        const steps = root.current.steps.slice();
        steps.splice(index + by, 0, steps.splice(index, 1)[0]);
        root.update({ steps: steps });
    }

    // A mao-shell action's name, in the user's language.
    function actionName(id: string): string {
        const l = Logic.label(id);
        if (l.key === "")
            return id;
        const params = Object.assign({}, l.params);
        for (const k of Object.keys(l.paramKeys))
            params[k] = TranslationService.tr(l.paramKeys[k]);
        const a = Logic.parseAction(id);
        if (a.kind === "sink" || a.kind === "source")
            params.device = Array.from(AudioService[`${a.kind}s`]).find(n => n.name === a.target)?.description || a.target;
        else if (a.kind === "bt-connect" || a.kind === "bt-disconnect")
            params.device = Array.from(BluetoothService.devices).find(dev => dev.address === a.target)?.name || a.target;
        return TranslationService.tr(l.key, params);
    }

    // What a step does, in a few words.
    function summary(step: var): string {
        if (step.type === "app")
            return ApplicationService.applicationName(step.id.replace(/\.desktop$/, "")) || ApplicationService.apps.find(a => a.id === step.id)?.name || step.id;
        if (step.type === "action")
            return root.actionName(step.id);
        if (step.type === "command")
            return Logic.commandLine(step.command);
        return step.target;
    }

    readonly property var stepIcons: ({ app: "apps", action: "sparkles", command: "terminal", open: "folder" })

    // mao-shell actions a step can run: the fixed ones and the audio and
    // paired Bluetooth devices there are now.
    readonly property var builtins: {
        const ids = Logic.ACTIONS.slice();
        for (const n of Array.from(AudioService.sinks))
            ids.push(`sink:${n.name}`);
        for (const n of Array.from(AudioService.sources))
            ids.push(`source:${n.name}`);
        for (const dev of Array.from(BluetoothService.devices)) {
            if (dev.paired)
                ids.push(`bt-connect:${dev.address}`, `bt-disconnect:${dev.address}`);
        }
        return ids.filter(id => Logic.validAction(id));
    }
    readonly property var matches: {
        const q = stepInput.text.trim().toLowerCase();
        if (root.stepType === "app")
            return q === "" ? [] : ApplicationService.search(stepInput.text).slice(0, 6).map(a => ({ step: { type: "app", id: a.id }, name: a.name }));
        if (root.stepType === "action")
            return root.builtins.map(id => ({ step: { type: "action", id: id }, name: root.actionName(id) }))
                .filter(m => q === "" || m.name.toLowerCase().includes(q)).slice(0, q === "" ? 12 : 8);
        return [];
    }

    // The actions.
    Repeater {
        model: root.value

        Row {
            id: entry

            required property var modelData
            required property int index

            spacing: ThemeService.spacingSm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: entry.modelData.icon ?? "sparkles"
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 14)

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    font.weight: entry.index === root.selected ? Font.DemiBold : Font.Normal
                    text: entry.modelData.name
                }

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    size: "sm"
                    mono: true
                    tone: "muted"
                    color: (entry.modelData.steps ?? []).length === 0 ? ThemeService.warning : ThemeService.textMuted
                    text: (entry.modelData.steps ?? []).length === 0 ? `${entry.modelData.keyword} · ${TranslationService.tr("settings.actions.noSteps")}`
                        : `${entry.modelData.keyword} · ${TranslationService.tr("settings.actions.steps", { count: entry.modelData.steps.length })}`
                }
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "edit"
                iconSize: "normal"
                selected: entry.index === root.selected
                label: `${TranslationService.tr("settings.actions.edit")}: ${entry.modelData.name}`
                onClicked: {
                    root.selected = entry.index === root.selected ? -1 : entry.index;
                    root.keywordError = "";
                    root.stepError = "";
                }
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-up"
                iconSize: "normal"
                enabled: entry.index > 0
                label: `${TranslationService.tr("settings.widgets.up")}: ${entry.modelData.name}`
                onClicked: root.moveAction(entry.index, -1)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-down"
                iconSize: "normal"
                enabled: entry.index < root.value.length - 1
                label: `${TranslationService.tr("settings.widgets.down")}: ${entry.modelData.name}`
                onClicked: root.moveAction(entry.index, 1)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "close"
                iconSize: "normal"
                label: `${TranslationService.tr("settings.apps.remove")}: ${entry.modelData.name}`
                onClicked: {
                    if (root.selected === entry.index)
                        root.selected = -1;
                    else if (root.selected > entry.index)
                        root.selected -= 1;
                    root.requested(root.value.filter((_, i) => i !== entry.index));
                }
            }
        }
    }

    ActionButton {
        visible: root.value.length < Logic.MAX_ACTIONS
        text: `+ ${TranslationService.tr("settings.actions.add")}`
        onClicked: root.addAction()
    }

    // The action being edited.
    Rectangle {
        visible: root.current !== null
        width: parent.width
        height: editor.implicitHeight + 2 * ThemeService.spacingLg
        radius: ThemeService.radius
        color: ThemeService.surfaceElevated
        border.width: 1
        border.color: ThemeService.border

        Column {
            id: editor

            x: ThemeService.spacingLg
            y: ThemeService.spacingLg
            width: parent.width - 2 * ThemeService.spacingLg
            spacing: ThemeService.spacingMd

            Flow {
                width: parent.width
                spacing: ThemeService.spacingMd

                TextField {
                    id: nameField

                    width: Math.min(editor.width, 280)
                    label: TranslationService.tr("settings.actions.name")
                    placeholder: TranslationService.tr("settings.actions.name")
                    maximumLength: Logic.MAX_NAME
                    text: root.current?.name ?? ""
                    onEdited: nameSave.restart()
                    onAccepted: nameSave.triggered()

                    Timer {
                        id: nameSave

                        interval: 600
                        onTriggered: {
                            if (nameField.text.trim() !== "" && nameField.text !== root.current?.name)
                                root.update({ name: nameField.text });
                        }
                    }
                }

                TextField {
                    id: keywordField

                    width: Math.min(editor.width, 200)
                    label: TranslationService.tr("settings.actions.keyword")
                    placeholder: TranslationService.tr("settings.actions.keyword")
                    maximumLength: 32
                    error: root.keywordError
                    text: root.current?.keyword ?? ""
                    onEdited: keywordSave.restart()
                    onAccepted: keywordSave.triggered()

                    Timer {
                        id: keywordSave

                        interval: 600
                        onTriggered: {
                            const k = keywordField.text.trim();
                            if (k === root.current?.keyword) {
                                root.keywordError = "";
                            } else if (!/^[a-z0-9][a-z0-9-]{0,31}$/.test(k)) {
                                root.keywordError = TranslationService.tr("settings.error.actionKeyword");
                            } else if (root.value.some((a, i) => a.keyword === k && i !== root.selected)) {
                                root.keywordError = TranslationService.tr("settings.error.actionKeywordTaken");
                            } else {
                                root.keywordError = "";
                                root.update({ keyword: k });
                            }
                        }
                    }
                }
            }

            TextField {
                id: descriptionField

                width: Math.min(editor.width, 500)
                label: TranslationService.tr("settings.actions.description")
                placeholder: TranslationService.tr("settings.actions.description")
                maximumLength: Logic.MAX_DESCRIPTION
                text: root.current?.description ?? ""
                onEdited: descriptionSave.restart()
                onAccepted: descriptionSave.triggered()

                Timer {
                    id: descriptionSave

                    interval: 600
                    onTriggered: {
                        if (descriptionField.text !== root.current?.description)
                            root.update({ description: descriptionField.text });
                    }
                }
            }

            Toggle {
                width: parent.width
                text: TranslationService.tr("settings.actions.confirm")
                checked: root.current?.confirm !== false
                onRequested: value => root.update({ confirm: value })
            }

            Toggle {
                width: parent.width
                text: TranslationService.tr("settings.actions.shortcut")
                checked: root.current?.shortcut === true
                onRequested: value => root.update({ shortcut: value })
            }

            TextLabel {
                visible: root.current?.shortcut === true
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.actions.shortcutHint", { name: `mao-shell:${Logic.shortcutName(root.current?.keyword ?? "")}` })
            }

            TextLabel {
                text: TranslationService.tr("settings.actions.icon")
                font.weight: Font.DemiBold
            }

            Flow {
                width: parent.width
                spacing: 2

                Repeater {
                    model: Icons.NAMES.filter(n => n !== "unknown")

                    IconButton {
                        required property string modelData

                        icon: modelData
                        iconSize: "normal"
                        label: modelData
                        selected: modelData === (root.current?.icon ?? "")
                        onClicked: root.update({ icon: modelData })
                    }
                }
            }

            TextLabel {
                text: TranslationService.tr("settings.actions.stepsTitle")
                font.weight: Font.DemiBold
            }

            TextLabel {
                visible: (root.current?.steps ?? []).length === 0
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.actions.noStepsHint")
            }

            Repeater {
                model: root.current?.steps ?? []

                Row {
                    id: stepRow

                    required property var modelData
                    required property int index

                    spacing: ThemeService.spacingSm

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        mono: true
                        tone: "muted"
                        text: `${stepRow.index + 1}.`
                    }

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.stepIcons[stepRow.modelData.type] ?? "unknown"
                    }

                    TextLabel {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(Math.round(ThemeService.textSize * 20), editor.width - Math.round(ThemeService.textSize * 12))
                        elide: Text.ElideRight
                        mono: stepRow.modelData.type === "command" || stepRow.modelData.type === "open"
                        text: root.summary(stepRow.modelData)
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "chevron-up"
                        iconSize: "normal"
                        enabled: stepRow.index > 0
                        label: TranslationService.tr("settings.widgets.up")
                        onClicked: root.moveStep(stepRow.index, -1)
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "chevron-down"
                        iconSize: "normal"
                        enabled: stepRow.index < (root.current?.steps ?? []).length - 1
                        label: TranslationService.tr("settings.widgets.down")
                        onClicked: root.moveStep(stepRow.index, 1)
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "close"
                        iconSize: "normal"
                        label: TranslationService.tr("settings.apps.remove")
                        onClicked: root.update({ steps: root.current.steps.filter((_, i) => i !== stepRow.index) })
                    }
                }
            }

            // A new step.
            Column {
                visible: (root.current?.steps ?? []).length < Logic.MAX_STEPS
                width: parent.width
                spacing: ThemeService.spacingSm

                SegmentedChoice {
                    width: parent.width
                    label: TranslationService.tr("settings.actions.addStep")
                    options: ["app", "action", "command", "open"].map(t => ({ value: t, text: TranslationService.tr(`settings.actions.type.${t}`) }))
                    selected: root.stepType
                    onChosen: value => {
                        root.stepType = value;
                        stepInput.text = "";
                        root.stepError = "";
                    }
                }

                Row {
                    spacing: ThemeService.spacingSm

                    TextField {
                        id: stepInput

                        width: Math.min(editor.width - Math.round(ThemeService.textSize * 8), 420)
                        label: TranslationService.tr(`settings.actions.input.${root.stepType}`)
                        placeholder: TranslationService.tr(`settings.actions.input.${root.stepType}`)
                        error: root.stepError
                        onEdited: root.stepError = ""
                        onAccepted: addTyped.clicked()
                    }

                    ActionButton {
                        id: addTyped

                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.stepType === "command" || root.stepType === "open"
                        text: TranslationService.tr("settings.actions.addStep")
                        onClicked: {
                            if (root.stepType === "command") {
                                const parsed = Logic.parseCommand(stepInput.text);
                                if (parsed.error !== "")
                                    root.stepError = TranslationService.tr("settings.actions.error.command");
                                else
                                    root.addStep({ type: "command", command: parsed.command });
                            } else if (root.stepType === "open") {
                                const target = stepInput.text.trim();
                                if (!Logic.validTarget(target))
                                    root.stepError = TranslationService.tr("settings.actions.error.open");
                                else
                                    root.addStep({ type: "open", target: target });
                            }
                        }
                    }
                }

                TextLabel {
                    visible: root.stepType === "command"
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr("settings.actions.commandHint")
                }

                Flow {
                    width: parent.width
                    spacing: ThemeService.spacingSm

                    Repeater {
                        model: root.matches

                        ActionButton {
                            required property var modelData

                            text: `+ ${modelData.name}`
                            onClicked: root.addStep(modelData.step)
                        }
                    }
                }
            }
        }
    }
}
