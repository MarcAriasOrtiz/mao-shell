pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.notifications
import qs.services.theme
import qs.services.focus
import qs.services.hyprland
import "../../services/hyprland/hyprlandOptionLogic.js" as HyprlandOptions

// One setting (a field of settingsLogic.js): its name, description and the
// control for its kind. Every change goes to SettingsService.apply at once;
// a refused value shows why and is not saved. Text and numbers are applied
// with Enter or when the field loses the focus. Application lists (Do Not
// Disturb exceptions, rules) offer the applications seen in the notification
// history and those already listed.
//
// A field with `option` (P5-031) is a Hyprland option: its value comes from
// and goes to HyprlandOptionService, with "Hyprland" to leave its own value.
//
// Properties: field ({ path, kind, ... }).
FocusScope {
    id: root

    property var field: null
    readonly property string path: root.field?.path ?? ""
    readonly property string option: root.field?.option ?? ""
    readonly property var current: root.option !== "" ? HyprlandOptions.shownValue(root.field, HyprlandOptionService.value(root.option)) : ConfigService.values && root.path !== "" ? SettingsService.value(root.path) : undefined
    property string error: ""
    readonly property bool textual: root.field?.kind === "text" || root.field?.kind === "time"
    readonly property var apps: root.field?.kind === "apps" || root.field?.kind === "rules"
        ? SettingsService.knownApps(NotificationService.history.map(e => e.appName)) : []

    onOptionChanged: if (root.option !== "") HyprlandOptionService.watch(root.option)

    function apply(value) {
        if (root.option !== "") {
            const stored = HyprlandOptions.storedValue(root.field, value);
            const failed = stored.error || HyprlandOptionService.set(root.option, stored.value);
            root.error = failed === "" ? "" : TranslationService.tr(failed);
            return failed === "";
        }
        const key = SettingsService.apply(root.path, value);
        root.error = key === "" ? "" : TranslationService.tr(key);
        return key === "";
    }

    // Back to Hyprland's own value.
    function applyOwn() {
        if (root.option === "") {
            root.apply(-1);
            return;
        }
        const failed = HyprlandOptionService.reset(root.option);
        root.error = failed === "" ? "" : TranslationService.tr(failed);
    }

    // Takes the focus, for opening on this field.
    function focusControl() {
        root.forceActiveFocus();
        (toggle.visible ? toggle : number.visible ? numberField : textField.visible ? textField : inlineSegments.visible ? inlineSegments : segments.visible ? segments : choices.visible ? choices : widgetEditor.active ? widgetEditor : fontPicker.active ? fontPicker : favorites.active ? favorites : appList).forceActiveFocus();
    }

    // A number with `own` (P5-030): -1 is Hyprland's own value, shown muted
    // in the field; minus and plus start from it.
    // A Hyprland option (P5-031) always has it, whatever its kind.
    readonly property bool ownKind: root.option !== "" || (root.kind === "number" && root.field?.own === true)
    readonly property bool ownActive: root.option !== "" ? !HyprlandOptionService.isSet(root.option) : root.ownKind && root.current === -1
    readonly property string ownValue: root.option !== "" ? String(HyprlandOptions.shownValue(root.field, HyprlandOptionService.ownValue(root.option)) ?? "") : root.ownKind ? (WindowLookService.own[root.path.split(".").pop()] ?? "") : ""
    readonly property string ownText: root.field?.ownText ?? TranslationService.tr("settings.own")
    // The number minus and plus start from.
    readonly property int base: root.ownActive ? (parseInt(root.ownValue, 10) || (root.field?.ownBase ?? 0)) : typeof root.current === "number" ? root.current : 0

    // Short controls sit on the right of the name; the rest go below it.
    readonly property string kind: root.field?.kind ?? ""
    readonly property bool sliderKind: root.kind === "number" && root.field?.slider === true
    // A number with `presets`: chosen among those values as segments.
    readonly property bool presetKind: root.kind === "number" && (root.field?.presets?.length ?? 0) > 0
    readonly property bool segmentKind: root.kind === "choice" || root.presetKind
    readonly property bool segmentsInline: root.segmentKind && segments.implicitWidth <= root.width * 0.55
    readonly property bool segmentsShown: root.segmentKind && segments.implicitWidth <= column.width
    readonly property bool sliderInline: root.sliderKind && root.width >= ThemeService.textSize * 44
    readonly property bool inline: root.ownKind || root.kind === "toggle" || root.kind === "number" || root.kind === "time" || root.segmentsInline || root.sliderInline

    implicitHeight: column.height + 2 * ThemeService.spacingMd
    width: parent?.width ?? 0
    height: implicitHeight

    // A row of its block's card (SettingsView): a light accent while it has
    // the focus.
    Rectangle {
        anchors.fill: parent
        radius: ThemeService.radius
        color: Qt.alpha(ThemeService.primary, 0.08)
        visible: root.activeFocus && FocusService.keyboard
    }

    Column {
        id: column

        x: ThemeService.spacingLg
        y: ThemeService.spacingMd
        width: root.width - 2 * ThemeService.spacingLg
        spacing: ThemeService.spacingSm

        Item {
            width: parent.width
            height: Math.max(texts.height, inlineHost.height)

            Column {
                id: texts

                anchors.left: parent.left
                anchors.right: root.inline ? inlineHost.left : parent.right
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

            // Holds the short controls (they move here from below).
            Row {
                id: inlineHost

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: ThemeService.spacingSm

                // Measures the button's label in bold (never shown).
                TextLabel {
                    id: ownBold

                    visible: false
                    font.bold: true
                    text: root.ownText
                }

                // Back to Hyprland's own value; marked while it is in use.
                ActionButton {
                    visible: root.ownKind
                    anchors.verticalCenter: parent.verticalCenter
                    // As wide marked (bold) or not, so the rows line up.
                    width: ownBold.implicitWidth + 2 * ThemeService.spacingMd
                    emphasized: root.ownActive
                    text: root.ownText
                    Accessible.description: root.field?.ownText ? "" : root.ownActive ? TranslationService.tr("settings.ownActive")
                        : root.ownValue !== "" ? TranslationService.tr("settings.ownValue", { value: root.ownValue }) : ""
                    onClicked: if (!root.ownActive) root.applyOwn()
                }

                Segments {
                    id: inlineSegments

                    visible: root.segmentsInline
                }
            }

            Toggle {
                id: toggle

                parent: inlineHost
                anchors.verticalCenter: parent?.verticalCenter
                visible: root.field?.kind === "toggle"
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                checked: root.current === true
                onRequested: value => root.apply(value)
            }
        }

        // Choice: joined segments, or one row per option when they do not
        // fit the width.
        // (Below the name; the copy on its right is in inlineHost.)
        Segments {
            id: segments

            visible: root.segmentsShown && !root.segmentsInline
            height: visible ? implicitHeight : 0
        }

        Column {
            id: choices

            visible: root.kind === "choice" && !root.segmentsShown
            width: Math.min(parent.width, Math.round(420 * ThemeService.uiScale))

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

        // Number with `slider`: a slider and its value (applied when it is
        // released or a key is pressed, so a drag saves once).
        Row {
            id: sliderRow

            readonly property real min: root.field?.min ?? 0
            readonly property real max: root.field?.max ?? 100

            parent: root.sliderInline ? inlineHost : column
            // Centred beside the name: a Row does not reset the y the column
            // gave it before it moved there.
            anchors.verticalCenter: root.sliderInline ? parent?.verticalCenter : undefined
            visible: root.field?.kind === "number" && root.field?.slider === true
            spacing: ThemeService.spacingMd

            Slider {
                id: slider

                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 18)
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                step: (root.field?.step ?? 5) / Math.max(1, sliderRow.max - sliderRow.min)
                value: typeof root.current === "number" ? (root.current - sliderRow.min) / Math.max(1, sliderRow.max - sliderRow.min) : 0
                onCommitted: v => root.apply(Math.round(sliderRow.min + v * (sliderRow.max - sliderRow.min)))
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                // The same width whatever the value, so the sliders line up.
                width: Math.max(implicitWidth, Math.round(ThemeService.textSize * 4))
                horizontalAlignment: Text.AlignRight
                text: `${Math.round(sliderRow.min + slider.target * (sliderRow.max - sliderRow.min))} ${root.field?.unit ?? "%"}`
            }
        }

        // Number: minus, value, plus.
        Row {
            id: number

            parent: inlineHost
            visible: root.field?.kind === "number" && root.field?.slider !== true && !root.presetKind
            spacing: ThemeService.spacingSm

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "minus"
                iconSize: "normal"
                label: TranslationService.tr("settings.decrease")
                enabled: typeof root.current === "number" && root.base > (root.field?.low ?? Math.max(0, root.field?.min ?? 0))
                onClicked: root.apply(root.base - 1)
            }

            TextField {
                id: numberField

                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 5)
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                maximumLength: 4
                // Hyprland's own value: an empty field showing it.
                placeholder: root.ownActive ? root.ownValue : ""
                readonly property string shown: root.ownActive ? "" : String(root.current ?? "")
                onAccepted: numberField.commit()
                onActiveFocusChanged: if (!numberField.activeFocus) numberField.commit()

                function commit() {
                    if (numberField.text !== numberField.shown && numberField.text.trim() !== "")
                        root.apply(numberField.text);
                    numberField.text = Qt.binding(() => numberField.shown);
                }

                Component.onCompleted: numberField.text = Qt.binding(() => numberField.shown)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "plus"
                iconSize: "normal"
                label: TranslationService.tr("settings.increase")
                enabled: typeof root.current === "number" && root.base < (root.field?.max ?? 0)
                onClicked: root.apply(root.base + 1)
            }
        }

        TextField {
            id: textField

            parent: root.kind === "time" ? inlineHost : column
            visible: root.textual
            width: root.field?.kind === "time" ? Math.round(ThemeService.textSize * 7) : Math.min(parent.width, 420)
            label: TranslationService.tr(`settings.field.${root.path}.label`)
            placeholder: root.field?.kind === "text" ? TranslationService.tr(`settings.field.${root.path}.placeholder`) : root.field?.kind === "time" ? "23:00" : ""
            maximumLength: root.field?.kind === "time" ? 5 : (root.field?.max ?? 100)
            error: root.textual ? root.error : ""
            onAccepted: textField.commit()
            onActiveFocusChanged: if (!textField.activeFocus) textField.commit()
            onEdited: root.error = ""

            function commit() {
                if (!root.textual || textField.text === String(root.current ?? ""))
                    return;
                if (root.apply(textField.text))
                    textField.text = Qt.binding(() => String(root.current ?? ""));
            }

            Component.onCompleted: textField.text = Qt.binding(() => String(root.current ?? ""))
        }

        IconEditor {
            visible: root.field?.kind === "icons"
            width: parent.width
        }

        Loader {
            active: root.field?.kind === "shortcuts"
            visible: active
            width: parent.width

            sourceComponent: ShortcutList {
                width: parent?.width ?? 0
            }
        }

        // Usage statistics (P5-020).
        Loader {
            id: usageStatistics

            active: root.field?.kind === "statistics"
            visible: usageStatistics.active
            width: parent.width

            sourceComponent: UsageStatistics {
                width: usageStatistics.width
            }
        }

        // Keyboard layouts (P5-029).
        Loader {
            id: keyboardPicker

            active: root.field?.kind === "keyboards"
            visible: keyboardPicker.active
            width: parent.width

            sourceComponent: KeyboardPicker {
                width: keyboardPicker.width
                value: Array.isArray(root.current) ? root.current : []
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                onRequested: list => root.apply(list)
            }
        }

        // The activity profiles and their rules (P5-018).
        Loader {
            id: activityEditor

            active: root.field?.kind === "activities"
            visible: activityEditor.active
            width: parent.width

            sourceComponent: ActivityEditor {
                width: activityEditor.width
                value: Array.isArray(root.current) ? root.current : []
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                onRequested: list => root.apply(list)
            }
        }

        Loader {
            id: ruleEditor

            active: root.field?.kind === "activityRules"
            visible: ruleEditor.active
            width: parent.width

            sourceComponent: ActivityRuleEditor {
                width: ruleEditor.width
                value: Array.isArray(root.current) ? root.current : []
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                onRequested: list => root.apply(list)
            }
        }

        // Hyprland window rules (P5-016).
        Loader {
            id: windowRuleEditor

            active: root.field?.kind === "windowRules"
            visible: windowRuleEditor.active
            width: parent.width

            sourceComponent: WindowRuleEditor {
                width: windowRuleEditor.width
                value: Array.isArray(root.current) ? root.current : []
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                onRequested: list => root.apply(list)
            }
        }

        // The monitors (P5-031): changed through MonitorService, not saved here.
        Loader {
            id: displayEditor

            active: root.field?.kind === "displays"
            visible: displayEditor.active
            width: parent.width

            sourceComponent: DisplayEditor {
                width: displayEditor.width
            }
        }

        // The import from a Hyprland .lua file (P5-031, HyprlandImportService).
        Loader {
            id: hyprlandImport

            active: root.field?.kind === "hyprlandImport"
            visible: hyprlandImport.active
            width: parent.width

            sourceComponent: HyprlandImport {
                width: hyprlandImport.width
            }
        }

        // The boot menu's look (P5-037, BootThemeService).
        Loader {
            id: bootTheme

            active: root.field?.kind === "bootTheme"
            visible: bootTheme.active
            width: parent.width

            sourceComponent: BootThemeEditor {
                width: bootTheme.width
            }
        }

        // The assistant's key (P6-001): kept through AssistantService.
        Loader {
            id: assistantKey

            active: root.field?.kind === "assistantKey"
            visible: assistantKey.active
            width: parent.width

            sourceComponent: AssistantKeyEditor {
                width: assistantKey.width
            }
        }

        // Every option of Hyprland (P5-031): changed through HyprlandOptionService.
        Loader {
            id: hyprlandAdvanced

            active: root.field?.kind === "hyprlandAdvanced"
            visible: hyprlandAdvanced.active
            width: parent.width

            sourceComponent: HyprlandAdvanced {
                width: hyprlandAdvanced.width
            }
        }

        // Hyprland's animations (P5-031): changed through HyprlandOptionService.
        Loader {
            id: animationEditor

            active: root.field?.kind === "hyprlandAnimations"
            visible: animationEditor.active
            width: parent.width

            sourceComponent: AnimationEditor {
                width: animationEditor.width
            }
        }

        // The user's launcher actions (P5-019).
        Loader {
            id: actionEditor

            active: root.field?.kind === "actions"
            visible: actionEditor.active
            width: parent.width

            sourceComponent: ActionEditor {
                width: actionEditor.width
                value: Array.isArray(root.current) ? root.current : []
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                onRequested: list => root.apply(list)
            }
        }

        // The palettes (P5-014): managed by PaletteService, not saved here.
        Loader {
            id: palettePicker

            active: root.field?.kind === "palettes"
            visible: palettePicker.active
            width: parent.width

            sourceComponent: PalettePicker {
                width: palettePicker.width
            }
        }

        Loader {
            id: layoutEditor

            active: root.field?.kind === "layouts"
            visible: layoutEditor.active
            width: parent.width

            sourceComponent: LayoutEditor {
                width: layoutEditor.width
            }
        }

        // An ordered list of installed applications (favourites, P5-010).
        Loader {
            id: favorites

            active: root.field?.kind === "favorites"
            visible: favorites.active
            width: parent.width

            sourceComponent: AppPicker {
                width: favorites.width
                value: root.current ?? []
                max: root.field?.max ?? 12
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                onRequested: list => root.apply(list)
            }
        }

        // An installed font family (P5-015).
        Loader {
            id: fontPicker

            active: root.field?.kind === "font"
            visible: fontPicker.active
            width: parent.width

            sourceComponent: FontPicker {
                width: fontPicker.width
                value: typeof root.current === "string" ? root.current : ""
                // What "System default" stands for: headings follow the
                // interface font.
                fallback: root.path === "fonts.numbers" ? "monospace" : root.path === "terminal.font" ? ThemeService.fontMono : root.path === "fonts.headings" ? ThemeService.font : "sans-serif"
                label: TranslationService.tr(`settings.field.${root.path}.label`)
                onRequested: family => root.apply(family)
            }
        }

        Loader {
            id: widgetEditor

            active: root.field?.kind === "widgets"
            visible: widgetEditor.active
            width: parent.width

            sourceComponent: WidgetEditor {
                width: widgetEditor.width
                edge: root.field?.edge ?? "top"
            }
        }

        // Applications: one switch each (Do Not Disturb exceptions).
        FocusScope {
            id: appList

            visible: root.field?.kind === "apps" || root.field?.kind === "rules"
            width: parent.width
            height: appColumn.height

            Column {
                id: appColumn

                width: parent.width
                spacing: ThemeService.spacingSm

                TextLabel {
                    visible: root.apps.length === 0
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    tone: "muted"
                    text: TranslationService.tr("settings.noApps")
                }

                Repeater {
                    model: root.field?.kind === "apps" ? root.apps : []

                    Item {
                        id: excepted

                        required property string modelData
                        readonly property bool on: Array.isArray(root.current) && root.current.includes(excepted.modelData)

                        width: appColumn.width
                        height: exceptionSwitch.height

                        TextLabel {
                            anchors.left: parent.left
                            anchors.right: exceptionSwitch.left
                            anchors.rightMargin: ThemeService.spacingMd
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: excepted.modelData
                        }

                        Toggle {
                            id: exceptionSwitch

                            anchors.right: parent.right
                            label: excepted.modelData
                            checked: excepted.on
                            onRequested: value => root.apply(value ? (root.current ?? []).concat([excepted.modelData])
                                : (root.current ?? []).filter(a => a !== excepted.modelData))
                        }
                    }
                }

                // Rules: importance and kind for each application.
                Repeater {
                    model: root.field?.kind === "rules" ? root.apps : []

                    Column {
                        id: ruled

                        required property string modelData
                        readonly property var rule: ConfigService.values && SettingsService.ruleOf(ruled.modelData)

                        function set(urgency: string, kind: string) {
                            const others = (root.current ?? []).filter(r => String(r?.app ?? "").toLowerCase() !== ruled.modelData.toLowerCase());
                            const added = urgency === "" && kind === "" ? [] : [Object.assign({ app: ruled.modelData },
                                urgency !== "" ? { urgency: urgency } : {}, kind !== "" ? { kind: kind } : {})];
                            root.apply(others.concat(added));
                        }

                        width: appColumn.width
                        spacing: ThemeService.spacingSm
                        bottomPadding: ThemeService.spacingSm

                        TextLabel {
                            font.bold: true
                            text: ruled.modelData
                        }

                        Choices {
                            title: TranslationService.tr("settings.rule.urgency")
                            options: ["", "low", "normal", "critical"]
                            keyPrefix: "settings.rule.urgency."
                            selected: ruled.rule?.urgency ?? ""
                            onChosen: value => ruled.set(value, ruled.rule?.kind ?? "")
                        }

                        Choices {
                            title: TranslationService.tr("settings.rule.kind")
                            options: ["", "info", "warning", "error"]
                            keyPrefix: "settings.rule.kind."
                            selected: ruled.rule?.kind ?? ""
                            onChosen: value => ruled.set(ruled.rule?.urgency ?? "", value)
                        }
                    }
                }
            }
        }

        TextLabel {
            visible: root.error !== "" && !root.textual
            width: parent.width
            wrapMode: Text.Wrap
            size: "sm"
            color: ThemeService.error
            text: root.error
        }
    }

    // A short exclusive choice in one row: a title and buttons, the selected
    // one emphasized. "" is the "automatic" option (key <keyPrefix>auto).
    component Choices: Row {
        id: choiceRow

        property string title: ""
        property var options: []
        property string keyPrefix: ""
        property string selected: ""

        signal chosen(string value)

        spacing: ThemeService.spacingSm

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 7)
            size: "sm"
            tone: "muted"
            text: choiceRow.title
        }

        Repeater {
            model: choiceRow.options

            ActionButton {
                id: choice

                required property string modelData

                text: TranslationService.tr(choiceRow.keyPrefix + (choice.modelData === "" ? "auto" : choice.modelData))
                emphasized: choiceRow.selected === choice.modelData
                Accessible.checkable: true
                Accessible.checked: choice.emphasized
                onClicked: choiceRow.chosen(choice.modelData)
            }
        }
    }

    // A choice's options as joined segments.
    component Segments: SegmentedChoice {
        width: implicitWidth
        label: TranslationService.tr(`settings.field.${root.path}.label`)
        options: root.presetKind
            ? Array.from(root.field.presets, p => ({ value: String(p), text: `${p} ${root.field.unit ?? ""}`.trim() }))
            : root.field?.kind === "choice"
            ? root.field.options.map(o => ({ value: o, text: TranslationService.tr(`settings.option.${root.path}.${o}`) })) : []
        selected: root.presetKind ? String(root.current) : typeof root.current === "string" ? root.current : ""
        onChosen: value => root.apply(root.presetKind ? Number(value) : value)
    }
}
