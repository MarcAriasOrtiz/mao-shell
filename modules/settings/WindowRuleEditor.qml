pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.inputs
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import "../../services/hyprland/windowRuleLogic.js" as Logic

// The window rules (P5-016, settings field kind "windowRules"): the general
// rules (every window) and the application rules, each on or off, edited,
// moved within its group and removed; the rule being edited below it with
// its name, the windows it matches and every property (empty: not set);
// the open applications with their opacity and blur now, to start a rule
// from; and the import of the user's own rules (read only). Only asks: the
// owner saves `requested(list)` and updates `value`.
Column {
    id: root

    property var value: []
    property string label: ""
    property int selected: -1
    readonly property var current: root.selected >= 0 ? root.value[root.selected] ?? null : null
    // Rules of the user's to import (their names in userRules).
    property var chosenImports: []

    signal requested(var list)

    spacing: ThemeService.spacingMd

    Component.onCompleted: WindowRuleService.readOpenEffects()

    function update(changes: var) {
        if (root.current === null)
            return;
        const list = root.value.slice();
        list[root.selected] = Object.assign({}, root.current, changes);
        root.requested(list);
    }

    // Sets (or, with undefined, removes) one property of the rule edited.
    function setProp(key: string, value: var) {
        if (root.current === null)
            return;
        const props = Object.assign({}, root.current.props);
        if (value === undefined)
            delete props[key];
        else
            props[key] = value;
        if (key === "opacity" && value === undefined)
            delete props.opacity_inactive;
        root.update({ props: props });
    }

    // Moves the rule at `index` by one place among the rules of its group.
    function moveRule(index: int, by: int) {
        const general = Logic.isGeneral(root.value[index]);
        let other = index + by;
        while (other >= 0 && other < root.value.length && Logic.isGeneral(root.value[other]) !== general)
            other += by;
        if (other < 0 || other >= root.value.length)
            return;
        const list = root.value.slice();
        [list[index], list[other]] = [list[other], list[index]];
        if (root.selected === index)
            root.selected = other;
        else if (root.selected === other)
            root.selected = index;
        root.requested(list);
    }

    function freeName(base: string): string {
        let name = base.replace(/[^A-Za-z0-9._-]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 60) || "rule";
        for (let n = 2; root.value.some(r => r.name === name); n++)
            name = `${base.slice(0, 60)}-${n}`;
        return name;
    }

    function addRule(cls: string, general: bool) {
        const rule = { name: root.freeName(general ? "general" : cls.replace(/^\^|\$$/g, "").replace(/\\/g, "").split(".").pop()), enabled: true,
            match: { class: general ? ".+" : cls, title: "" }, props: {} };
        root.requested(root.value.concat([rule]));
        root.selected = root.value.length;
    }

    function summary(rule: var): string {
        const parts = Logic.summaryParts(rule.props).map(p => {
            const name = TranslationService.tr(`settings.windowRules.prop.${p.key}`);
            return typeof p.value === "boolean" ? (p.value ? name : TranslationService.tr("settings.windowRules.not", { name: name })) : `${name} ${p.value}`;
        });
        return parts.length === 0 ? TranslationService.tr("settings.windowRules.nothing") : parts.join(" · ");
    }

    // A list of rules: the general ones or the others.
    component RuleList: Column {
        id: list

        property bool general: true

        width: parent.width
        spacing: ThemeService.spacingSm

        TextLabel {
            text: TranslationService.tr(list.general ? "settings.windowRules.general" : "settings.windowRules.apps")
            font.weight: Font.DemiBold
        }

        TextLabel {
            visible: !root.value.some(r => Logic.isGeneral(r) === list.general)
            width: parent.width
            wrapMode: Text.Wrap
            size: "sm"
            tone: "muted"
            text: TranslationService.tr(list.general ? "settings.windowRules.noGeneral" : "settings.windowRules.noApps")
        }

        Repeater {
            model: root.value.map((r, i) => ({ rule: r, index: i })).filter(e => Logic.isGeneral(e.rule) === list.general)

            Row {
                id: entry

                required property var modelData
                readonly property var rule: entry.modelData.rule
                readonly property int index: entry.modelData.index

                spacing: ThemeService.spacingSm

                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    emphasized: entry.rule.enabled
                    text: entry.rule.enabled ? `✓ ${TranslationService.tr("settings.windowRules.on")}` : TranslationService.tr("settings.windowRules.off")
                    Accessible.name: `${entry.rule.name}: ${text}`
                    onClicked: {
                        const all = root.value.slice();
                        all[entry.index] = Object.assign({}, entry.rule, { enabled: !entry.rule.enabled });
                        root.requested(all);
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(ThemeService.textSize * 10, list.width - ThemeService.textSize * 22)

                    TextLabel {
                        width: parent.width
                        elide: Text.ElideRight
                        font.weight: entry.index === root.selected ? Font.DemiBold : Font.Normal
                        text: list.general ? entry.rule.name : `${entry.rule.name} · ${entry.rule.match.class || entry.rule.match.title}`
                    }

                    TextLabel {
                        width: parent.width
                        elide: Text.ElideRight
                        size: "sm"
                        tone: "muted"
                        text: root.summary(entry.rule)
                    }
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "edit"
                    iconSize: "normal"
                    selected: entry.index === root.selected
                    label: `${TranslationService.tr("settings.actions.edit")}: ${entry.rule.name}`
                    onClicked: root.selected = entry.index === root.selected ? -1 : entry.index
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "chevron-up"
                    iconSize: "normal"
                    label: `${TranslationService.tr("settings.widgets.up")}: ${entry.rule.name}`
                    onClicked: root.moveRule(entry.index, -1)
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "chevron-down"
                    iconSize: "normal"
                    label: `${TranslationService.tr("settings.widgets.down")}: ${entry.rule.name}`
                    onClicked: root.moveRule(entry.index, 1)
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "close"
                    iconSize: "normal"
                    label: `${TranslationService.tr("settings.apps.remove")}: ${entry.rule.name}`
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
    }

    // One property of the rule edited: its name and its control.
    component PropRow: Item {
        id: prop

        required property var modelData
        readonly property var value: root.current?.props?.[prop.modelData.key]
        // Monitors: the connected ones, plus the one set if it is not connected.
        readonly property var monitors: prop.modelData.kind !== "monitor" ? []
            : HyprlandService.monitorNames.concat(prop.value !== undefined && !HyprlandService.monitorNames.includes(prop.value) ? [prop.value] : [])
        readonly property bool chips: prop.modelData.kind === "bool" || prop.modelData.kind === "choice" || prop.monitors.length > 0

        width: parent.width
        height: Math.max(name.implicitHeight, prop.chips ? chipsControl.height : field.height)

        TextLabel {
            id: name

            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 13)
            elide: Text.ElideRight
            text: TranslationService.tr(`settings.windowRules.prop.${prop.modelData.key}`)
        }

        ChoiceChips {
            id: chipsControl

            visible: prop.chips
            x: name.width + ThemeService.spacingMd
            width: parent.width - x
            anchors.verticalCenter: parent.verticalCenter
            // None marked: not set; the marked one again: not set.
            options: prop.modelData.kind === "bool"
                ? [{ value: "true", text: TranslationService.tr("settings.windowRules.yes") }, { value: "false", text: TranslationService.tr("settings.windowRules.no") }]
                : prop.modelData.kind === "monitor" ? prop.monitors.map(m => ({ value: m, text: m }))
                : (prop.modelData.options ?? []).map(o => ({ value: o, text: TranslationService.tr(`settings.windowRules.option.${o}`) }))
            selected: prop.value === undefined ? "" : String(prop.value)
            onChosen: v => root.setProp(prop.modelData.key, v === chipsControl.selected ? undefined : prop.modelData.kind === "bool" ? v === "true" : v)
        }

        TextField {
            id: field

            visible: !prop.chips
            x: name.width + ThemeService.spacingMd
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * (prop.modelData.kind === "text" || prop.modelData.kind === "monitor" || prop.modelData.kind === "size" ? 10 : 7))
            label: `${name.text} (${TranslationService.tr("settings.windowRules.emptyUnset")})`
            placeholder: "–"
            readonly property string shown: prop.value === undefined ? "" : prop.modelData.kind === "opacity" ? String(Math.round(prop.value * 100)) : String(prop.value)
            text: field.shown
            onAccepted: field.commit()
            onActiveFocusChanged: if (!field.activeFocus) field.commit()

            function commit() {
                const t = field.text.trim();
                if (t === field.shown)
                    return;
                if (t === "") {
                    root.setProp(prop.modelData.key, undefined);
                    return;
                }
                const kind = prop.modelData.kind;
                root.setProp(prop.modelData.key, kind === "int" ? Number(t) : kind === "opacity" ? Number(t.replace("%", "")) / 100 : t);
                field.text = Qt.binding(() => field.shown);
            }
        }

        TextLabel {
            visible: !prop.chips && (prop.modelData.kind === "opacity" || prop.modelData.kind === "int")
            anchors.left: field.right
            anchors.leftMargin: ThemeService.spacingSm
            anchors.verticalCenter: parent.verticalCenter
            tone: "muted"
            text: prop.modelData.kind === "opacity" ? "%" : "px"
        }

        Rectangle {
            visible: prop.modelData.kind === "color" && prop.value !== undefined
            anchors.left: field.right
            anchors.leftMargin: ThemeService.spacingSm
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 1.4)
            height: width
            radius: ThemeService.radiusSm
            color: prop.value ?? "transparent"
            border.width: 1
            border.color: ThemeService.border
        }
    }

    RuleList {
        general: true
    }

    ActionButton {
        text: `+ ${TranslationService.tr("settings.windowRules.addGeneral")}`
        enabled: root.value.length < Logic.MAX_RULES
        onClicked: root.addRule("", true)
    }

    RuleList {
        general: false
    }

    // A new application rule: its class, typed or taken from an open
    // application below.
    Row {
        spacing: ThemeService.spacingSm

        TextField {
            id: newClass

            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 14)
            label: TranslationService.tr("settings.windowRules.class")
            placeholder: TranslationService.tr("settings.windowRules.classPlaceholder")
            onAccepted: addButton.clicked()
        }

        ActionButton {
            id: addButton

            anchors.verticalCenter: parent.verticalCenter
            text: `+ ${TranslationService.tr("settings.windowRules.addApp")}`
            enabled: newClass.text.trim() !== "" && root.value.length < Logic.MAX_RULES
            onClicked: {
                root.addRule(newClass.text.trim(), false);
                newClass.clear();
            }
        }
    }

    // The rule being edited.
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
            spacing: ThemeService.spacingSm

            Row {
                spacing: ThemeService.spacingMd

                Column {
                    spacing: 2

                    TextLabel {
                        size: "sm"
                        tone: "muted"
                        text: TranslationService.tr("settings.actions.name")
                    }

                    TextField {
                        id: nameField

                        width: Math.round(ThemeService.textSize * 12)
                        label: TranslationService.tr("settings.actions.name")
                        placeholder: TranslationService.tr("settings.actions.name")
                        text: root.current?.name ?? ""
                        onAccepted: nameField.commit()
                        onActiveFocusChanged: if (!nameField.activeFocus) nameField.commit()

                        function commit() {
                            if (root.current !== null && nameField.text.trim() !== root.current.name)
                                root.update({ name: nameField.text.trim() });
                            nameField.text = Qt.binding(() => root.current?.name ?? "");
                        }
                    }
                }

                Column {
                    visible: root.current !== null && !Logic.isGeneral(root.current)
                    spacing: 2

                    TextLabel {
                        size: "sm"
                        tone: "muted"
                        text: TranslationService.tr("settings.windowRules.class")
                    }

                    TextField {
                        id: classField

                        width: Math.round(ThemeService.textSize * 12)
                        label: TranslationService.tr("settings.windowRules.class")
                        placeholder: TranslationService.tr("settings.windowRules.class")
                        text: root.current?.match?.class ?? ""
                        onAccepted: classField.commit()
                        onActiveFocusChanged: if (!classField.activeFocus) classField.commit()

                        function commit() {
                            if (root.current !== null && classField.text !== root.current.match.class)
                                root.update({ match: { class: classField.text, title: root.current.match.title } });
                            classField.text = Qt.binding(() => root.current?.match?.class ?? "");
                        }
                    }
                }

                Column {
                    visible: root.current !== null && !Logic.isGeneral(root.current)
                    spacing: 2

                    TextLabel {
                        size: "sm"
                        tone: "muted"
                        text: TranslationService.tr("settings.windowRules.title")
                    }

                    TextField {
                        id: titleField

                        width: Math.round(ThemeService.textSize * 12)
                        label: TranslationService.tr("settings.windowRules.title")
                        placeholder: TranslationService.tr("settings.windowRules.title")
                        text: root.current?.match?.title ?? ""
                        onAccepted: titleField.commit()
                        onActiveFocusChanged: if (!titleField.activeFocus) titleField.commit()

                        function commit() {
                            if (root.current !== null && titleField.text !== root.current.match.title)
                                root.update({ match: { class: root.current.match.class, title: titleField.text } });
                            titleField.text = Qt.binding(() => root.current?.match?.title ?? "");
                        }
                    }
                }
            }

            TextLabel {
                visible: root.current !== null && !Logic.isGeneral(root.current)
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.windowRules.matchHint")
            }

            TextLabel {
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.windowRules.chipsHint")
            }

            Repeater {
                model: ["effects", "behaviour"]

                Column {
                    id: group

                    required property string modelData

                    width: editor.width
                    spacing: ThemeService.spacingSm

                    TextLabel {
                        topPadding: ThemeService.spacingSm
                        text: TranslationService.tr(`settings.windowRules.group.${group.modelData}`)
                        font.weight: Font.DemiBold
                    }

                    Repeater {
                        model: Logic.PROPS.filter(p => p.group === group.modelData)

                        PropRow {}
                    }
                }
            }
        }
    }

    // The open applications and their effects now.
    TextLabel {
        topPadding: ThemeService.spacingMd
        text: TranslationService.tr("settings.windowRules.open")
        font.weight: Font.DemiBold
    }

    TextLabel {
        visible: WindowRuleService.openEffects.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.windowRules.noOpen")
    }

    Repeater {
        model: WindowRuleService.openEffects

        Row {
            id: open

            required property var modelData

            spacing: ThemeService.spacingSm

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 14)
                elide: Text.ElideRight
                text: ApplicationService.applicationName(open.modelData.class) || open.modelData.class
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 14)
                size: "sm"
                tone: "muted"
                text: [open.modelData.opacity === null ? "" : TranslationService.tr("settings.windowRules.opacityNow", { value: Math.round(open.modelData.opacity * 100) }),
                    open.modelData.blur === null ? "" : TranslationService.tr(open.modelData.blur ? "settings.windowRules.blurOn" : "settings.windowRules.blurOff")].filter(t => t !== "").join(" · ")
            }

            ActionButton {
                anchors.verticalCenter: parent.verticalCenter
                text: TranslationService.tr("settings.windowRules.ruleFor")
                enabled: root.value.length < Logic.MAX_RULES
                onClicked: root.addRule(Logic.exactClass(open.modelData.class), false)
            }
        }
    }

    ActionButton {
        text: TranslationService.tr("settings.windowRules.refreshOpen")
        onClicked: WindowRuleService.readOpenEffects()
    }

    // Import of the user's own rules (read only).
    TextLabel {
        topPadding: ThemeService.spacingMd
        text: TranslationService.tr("settings.windowRules.import")
        font.weight: Font.DemiBold
    }

    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.windowRules.importHint", { file: WindowRuleService.importFile })
    }

    Row {
        spacing: ThemeService.spacingSm

        ActionButton {
            emphasized: true
            text: TranslationService.tr("settings.windowRules.chooseFile")
            onClicked: {
                root.chosenImports = [];
                WindowRuleService.chooseFile();
            }
        }

        ActionButton {
            text: TranslationService.tr(WindowRuleService.userStatus === "reading" ? "settings.windowRules.reading" : "settings.windowRules.read")
            enabled: WindowRuleService.userStatus !== "reading"
            onClicked: {
                root.chosenImports = [];
                WindowRuleService.readUserRules();
            }
        }
    }

    TextLabel {
        visible: WindowRuleService.chooserError !== ""
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.windowRules.noChooser")
    }

    TextLabel {
        visible: WindowRuleService.userStatus === "unavailable" || (WindowRuleService.userStatus === "ready" && WindowRuleService.userRules.length === 0)
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr(WindowRuleService.userStatus === "unavailable" ? "settings.windowRules.readFailed" : "settings.windowRules.noUserRules")
    }

    Repeater {
        model: WindowRuleService.userStatus === "ready" ? WindowRuleService.userRules : []

        Row {
            id: user

            required property var modelData
            readonly property bool chosen: root.chosenImports.includes(user.modelData.rule.name)
            // A mao-shell rule has this name: importing replaces it.
            readonly property bool imported: root.value.some(r => r.name === user.modelData.rule.name)

            spacing: ThemeService.spacingSm

            ActionButton {
                anchors.verticalCenter: parent.verticalCenter
                enabled: user.modelData.importable
                emphasized: user.chosen
                text: user.chosen ? `✓ ${TranslationService.tr("settings.windowRules.chosen")}` : TranslationService.tr("settings.windowRules.choose")
                Accessible.name: `${user.modelData.original}: ${text}`
                onClicked: root.chosenImports = user.chosen ? root.chosenImports.filter(n => n !== user.modelData.rule.name)
                    : root.chosenImports.concat([user.modelData.rule.name])
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(ThemeService.textSize * 14, root.width - ThemeService.textSize * 10)

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    text: `${user.modelData.original} · ${user.modelData.rule.match.class || user.modelData.rule.match.title}`
                }

                TextLabel {
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    tone: "muted"
                    text: user.modelData.importable ? (user.imported ? `${TranslationService.tr("settings.windowRules.replaces")} · ` : "") + root.summary(user.modelData.rule)
                        : TranslationService.tr("settings.windowRules.notImportable", { what: user.modelData.issues.map(i => i.split(":")[1]).join(", ") })
                }
            }
        }
    }

    ActionButton {
        visible: WindowRuleService.userStatus === "ready" && WindowRuleService.userRules.some(r => r.importable)
        emphasized: root.chosenImports.length > 0
        enabled: root.chosenImports.length > 0
        text: TranslationService.tr("settings.windowRules.importChosen", { n: root.chosenImports.length })
        onClicked: {
            if (WindowRuleService.importRules(root.chosenImports) === "")
                root.chosenImports = [];
        }
    }
}
