pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import "../../services/config/settingsLogic.js" as Settings
import "../../services/hyprland/hyprlandCatalogLogic.js" as Logic

// Every option of Hyprland (P5-031, settings field kind "hyprlandAdvanced"):
// by category, those mao-shell changes, or found by words. Each with
// Hyprland's own explanation, a control for its kind and "Hyprland" to leave
// its own value; the ones changed in another section lead there, and those
// that cannot be changed say why. Applied at once by HyprlandOptionService.
Column {
    id: root

    // "" the options mao-shell changes.
    property string category: "general"
    readonly property int page: 25
    property int most: root.page
    readonly property bool searching: search.text.trim() !== ""
    // Keeps its rows while a value changes: only this list follows isSet.
    readonly property var setNames: HyprlandOptionService.settings.options.map(o => o.name)
    readonly property var found: root.searching ? Logic.find(HyprlandOptionService.catalog, "", search.text)
        : root.category !== "" ? Logic.find(HyprlandOptionService.catalog, root.category, "") : HyprlandOptionService.catalog.filter(o => root.setNames.includes(o.name))

    spacing: ThemeService.spacingMd
    topPadding: ThemeService.spacingSm

    onSearchingChanged: root.most = root.page
    onCategoryChanged: root.most = root.page

    Component.onCompleted: HyprlandOptionService.readCatalog()

    TextField {
        id: search

        width: Math.min(parent.width, Math.round(420 * ThemeService.uiScale))
        icon: "search"
        placeholder: TranslationService.tr("settings.hyprlandAdvanced.search")
        maximumLength: 80
    }

    ChoiceChips {
        width: parent.width
        options: [{ value: "", text: TranslationService.tr("settings.hyprlandAdvanced.set", { n: root.setNames.length }) }]
            .concat(Logic.categories(HyprlandOptionService.catalog).map(c => ({ value: c, text: c })))
        selected: root.searching ? "-" : root.category
        onChosen: value => {
            search.clear();
            root.category = value;
        }
    }

    Note {
        text: HyprlandOptionService.catalogStatus === "unavailable" ? TranslationService.tr("settings.hyprlandAdvanced.unavailable")
            : HyprlandOptionService.catalogStatus !== "ready" ? TranslationService.tr("settings.hyprlandAdvanced.reading")
            : root.found.length > 0 ? TranslationService.tr("settings.hyprlandAdvanced.count", { n: root.found.length })
            : TranslationService.tr(root.searching ? "settings.hyprlandAdvanced.none" : "settings.hyprlandAdvanced.noneSet")
    }

    Repeater {
        model: Math.min(root.most, root.found.length)

        OptionEntry {}
    }

    ActionButton {
        visible: root.found.length > root.most
        text: TranslationService.tr("settings.hyprlandAdvanced.more", { n: root.found.length - root.most })
        onClicked: root.most += root.page
    }

    component Note: TextLabel {
        width: parent?.width ?? 0
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
    }

    component OptionEntry: Column {
        id: entry

        required property int index
        readonly property var option: root.found[entry.index] ?? null
        readonly property string name: entry.option?.name ?? ""
        // The section with a field of its own for it, "" for none.
        readonly property string section: entry.option === null ? "" : entry.option.blocked === "windows" || entry.option.blocked === "keyboard" ? entry.option.blocked
            : Settings.sectionOf(`hyprland.${entry.name}`)
        readonly property string kind: HyprlandOptionService.kind(entry.name)
        readonly property bool editable: entry.section === "" && entry.option?.blocked === "" && entry.kind !== ""
        readonly property string control: entry.editable ? Logic.control(entry.option, entry.kind) : ""
        readonly property bool own: !HyprlandOptionService.isSet(entry.name)
        readonly property var value: HyprlandOptionService.value(entry.name)
        property string error: ""

        function change(value: var) {
            const key = HyprlandOptionService.set(entry.name, value);
            entry.error = key === "" ? "" : TranslationService.tr(key);
        }

        // Another option in the same row (a new search).
        onNameChanged: {
            entry.error = "";
            if (entry.name !== "")
                HyprlandOptionService.watch(entry.name);
        }

        width: root.width
        spacing: ThemeService.spacingSm

        Item {
            width: parent.width
            height: Math.max(texts.height, controls.height)

            Column {
                id: texts

                anchors.left: parent.left
                anchors.right: controls.left
                anchors.rightMargin: ThemeService.spacingMd
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    width: parent.width
                    wrapMode: Text.WrapAnywhere
                    text: entry.name
                }

                Note {
                    visible: text !== ""
                    text: entry.option?.description ?? ""
                }

                Note {
                    visible: text !== ""
                    text: entry.section !== "" ? TranslationService.tr("settings.hyprlandAdvanced.elsewhere", { section: TranslationService.tr(`settings.section.${entry.section}`) })
                        : entry.option?.blocked === "unsafe" ? TranslationService.tr("settings.hyprlandAdvanced.unsafe")
                        : entry.kind === "" ? (HyprlandOptionService.wasRead(entry.name) ? TranslationService.tr("settings.hyprlandAdvanced.unreadable") : "")
                        : entry.control !== "text" ? ""
                        : entry.kind === "int" && entry.option.color ? TranslationService.tr("settings.hyprlandAdvanced.hint.color")
                        : ["gradient", "vec2", "css"].includes(entry.kind) ? TranslationService.tr(`settings.hyprlandAdvanced.hint.${entry.kind}`)
                        : entry.option.min !== null && entry.option.max !== null ? TranslationService.tr("settings.hyprlandAdvanced.range", { min: entry.option.min, max: entry.option.max }) : ""
                }

                TextLabel {
                    width: parent.width
                    visible: text !== ""
                    wrapMode: Text.Wrap
                    size: "sm"
                    color: ThemeService.error
                    text: entry.error !== "" ? entry.error : !entry.own && Logic.wasRefused(HyprlandOptionService.refused, entry.name) ? TranslationService.tr("settings.hyprlandAdvanced.refused") : ""
                }
            }

            Row {
                id: controls

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: ThemeService.spacingSm

                TextLabel {
                    id: ownBold

                    visible: false
                    font.bold: true
                    text: TranslationService.tr("settings.own")
                }

                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: entry.editable
                    width: ownBold.implicitWidth + 2 * ThemeService.spacingMd
                    emphasized: entry.own
                    text: TranslationService.tr("settings.own")
                    Accessible.description: entry.own ? TranslationService.tr("settings.ownActive") : entry.name
                    onClicked: {
                        entry.error = "";
                        if (!entry.own)
                            HyprlandOptionService.reset(entry.name);
                    }
                }

                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: entry.section !== ""
                    text: TranslationService.tr("settings.hyprlandAdvanced.go")
                    Accessible.description: entry.name
                    onClicked: SettingsService.openSection(entry.section, `hyprland.${entry.name}`)
                }

                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: entry.control === "toggle"
                    label: entry.name
                    checked: entry.value === true
                    onRequested: value => entry.change(value)
                }

                TextField {
                    id: field

                    readonly property string shown: entry.control === "text" ? Logic.shownText(entry.option, entry.kind, entry.value) : ""

                    anchors.verticalCenter: parent.verticalCenter
                    visible: entry.control === "text"
                    width: Math.round(ThemeService.textSize * (["int", "float", "vec2", "css"].includes(entry.kind) && !entry.option?.color ? 7 : 16))
                    label: entry.name
                    maximumLength: 500
                    onAccepted: field.commit()
                    onActiveFocusChanged: if (!field.activeFocus) field.commit()
                    onEdited: entry.error = ""

                    function commit() {
                        if (entry.control === "text" && field.text !== field.shown) {
                            const parsed = Logic.parseText(entry.option, entry.kind, field.text);
                            if (parsed.error !== "") {
                                // Kept as written, to correct it.
                                entry.error = TranslationService.tr(parsed.error);
                                return;
                            }
                            entry.change(parsed.value);
                        }
                        field.text = Qt.binding(() => field.shown);
                    }

                    Component.onCompleted: field.text = Qt.binding(() => field.shown)

                    Connections {
                        target: entry

                        // What was written belongs to the option before.
                        function onNameChanged() {
                            field.text = Qt.binding(() => field.shown);
                        }

                        function onOwnChanged() {
                            field.text = Qt.binding(() => field.shown);
                        }
                    }
                }
            }
        }

        ChoiceChips {
            visible: entry.control === "choice"
            width: parent.width
            options: visible ? entry.option.choices.map(c => ({ value: String(c.value), text: c.text })) : []
            selected: String(entry.value)
            onChosen: value => entry.change(Number(value))
        }
    }
}
