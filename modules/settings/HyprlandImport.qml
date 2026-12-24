pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import "../../services/hyprland/hyprlandImportLogic.js" as Logic

// The import of Hyprland's settings from a .lua file (P5-031, settings field
// kind "hyprlandImport"): the file, then what it sets by kind, each with the
// value in the file and the one Hyprland has now, to choose which go to
// mao-shell. Displays are tried one by one, with the question that keeps
// them. What cannot be imported is listed with the reason. Only asks:
// HyprlandImportService reads the file, which never changes.
Column {
    id: root

    property var chosen: []
    property string error: ""
    readonly property bool ready: HyprlandImportService.status === "ready"
    readonly property var entries: HyprlandImportService.entries
    readonly property var choosable: root.entries.filter(Logic.choosable)
    // The chosen ones that can still be imported.
    readonly property var picked: root.choosable.map(e => e.id).filter(id => root.chosen.includes(id))

    spacing: ThemeService.spacingMd
    topPadding: ThemeService.spacingSm

    function start() {
        root.chosen = [];
        root.error = "";
    }

    function valueText(value: var): string {
        if (value === undefined || value === null)
            return "—";
        if (typeof value === "boolean")
            return TranslationService.tr(value ? "settings.hyprlandImport.on" : "settings.hyprlandImport.off");
        if (value === "" || value === "[[EMPTY]]")
            return TranslationService.tr("settings.hyprlandImport.empty");
        if (typeof value === "number")
            return String(Number(value.toFixed(3)));
        if (typeof value === "object" && value.leaf !== undefined)
            return value.enabled ? [value.speed / 10 + " s", value.bezier, value.style].filter(t => t !== "").join(" · ") : root.valueText(false);
        return typeof value === "object" ? Array.from(value).join(", ") : String(value);
    }

    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.hyprlandImport.hint", { file: HyprlandImportService.file })
    }

    Row {
        spacing: ThemeService.spacingSm

        ActionButton {
            emphasized: !root.ready
            text: TranslationService.tr("settings.windowRules.chooseFile")
            onClicked: {
                root.start();
                HyprlandImportService.chooseFile();
            }
        }

        ActionButton {
            text: TranslationService.tr(HyprlandImportService.status === "reading" ? "settings.windowRules.reading"
                : HyprlandImportService.status === "idle" ? "settings.hyprlandImport.read" : "settings.windowRules.read")
            enabled: HyprlandImportService.status !== "reading"
            onClicked: {
                root.start();
                HyprlandImportService.read();
            }
        }
    }

    Note {
        visible: HyprlandImportService.chooserError !== ""
        text: TranslationService.tr("settings.windowRules.noChooser")
    }

    Note {
        visible: text !== ""
        text: HyprlandImportService.status === "unavailable" ? TranslationService.tr("settings.windowRules.readFailed")
            : HyprlandImportService.status === "noHyprland" ? TranslationService.tr("settings.hyprlandImport.noHyprland")
            : root.ready && root.entries.length === 0 ? TranslationService.tr("settings.hyprlandImport.nothing") : ""
    }

    Note {
        visible: root.ready && HyprlandImportService.errors.length > 0
        text: TranslationService.tr("settings.hyprlandImport.errors", { what: HyprlandImportService.errors.map(e => e.split(":")[0]).join(", ") })
    }

    Note {
        visible: root.ready && root.entries.length > 0 && root.choosable.length === 0
        text: TranslationService.tr("settings.hyprlandImport.allKept")
    }

    Row {
        visible: root.choosable.length > 0
        spacing: ThemeService.spacingSm

        ActionButton {
            readonly property var sure: root.choosable.filter(e => !e.unsure).map(e => e.id)
            readonly property bool none: root.picked.length > 0

            text: TranslationService.tr(none ? "settings.hyprlandImport.chooseNone" : "settings.hyprlandImport.chooseAll")
            onClicked: root.chosen = none ? [] : sure
        }

        ActionButton {
            emphasized: root.picked.length > 0
            enabled: root.picked.length > 0
            text: TranslationService.tr("settings.hyprlandImport.importChosen", { n: root.picked.length })
            onClicked: {
                const failed = HyprlandImportService.importEntries(root.picked) !== "";
                root.start();
                root.error = failed ? TranslationService.tr("settings.error.save") : "";
            }
        }
    }

    Note {
        visible: root.error !== ""
        text: root.error
    }

    Repeater {
        model: ["options", "animations", "curves", "monitors", "other"]

        Column {
            id: group

            required property string modelData
            // What can be done first, then what mao-shell has, then the rest.
            readonly property var entries: ["new", "kept", "no"].reduce((all, state) => all.concat(root.entries.filter(e => e.group === group.modelData && e.state === state)), [])

            visible: group.entries.length > 0
            width: root.width
            spacing: ThemeService.spacingSm

            TextLabel {
                topPadding: ThemeService.spacingSm
                font.weight: Font.DemiBold
                text: TranslationService.tr(`settings.hyprlandImport.group.${group.modelData}`)
            }

            Repeater {
                model: group.entries

                EntryRow {}
            }
        }
    }

    component Note: TextLabel {
        width: root.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
    }

    component EntryRow: Item {
        id: entry

        required property var modelData
        readonly property bool picked: root.chosen.includes(entry.modelData.id)
        readonly property bool monitor: entry.modelData.group === "monitors"

        width: root.width
        height: Math.max(texts.height, button.visible ? button.height : 0)

        Column {
            id: texts

            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (button.visible ? button.width + ThemeService.spacingMd : 0)

            TextLabel {
                width: parent.width
                elide: Text.ElideRight
                tone: entry.modelData.state === "new" ? "normal" : "muted"
                text: `${entry.modelData.name || TranslationService.tr("settings.hyprlandImport.anyMonitor")}: ${root.valueText(entry.modelData.value)}`
            }

            TextLabel {
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                visible: text !== ""
                text: entry.modelData.state === "kept" ? `✓ ${TranslationService.tr(entry.monitor ? "settings.hyprlandImport.already" : "settings.hyprlandImport.kept")}`
                    : entry.modelData.state === "no" ? TranslationService.tr(`settings.hyprlandImport.reason.${entry.modelData.reason}`)
                    : [entry.modelData.now === undefined ? "" : TranslationService.tr("settings.hyprlandImport.now", { value: root.valueText(entry.modelData.now) }),
                        entry.modelData.unsure ? TranslationService.tr("settings.hyprlandImport.unsure") : ""].filter(t => t !== "").join(" · ")
            }
        }

        ActionButton {
            id: button

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: entry.modelData.state === "new"
            enabled: !entry.monitor || MonitorService.trial === null
            emphasized: entry.picked
            text: entry.monitor ? TranslationService.tr("settings.hyprlandImport.try")
                : entry.picked ? `✓ ${TranslationService.tr("settings.windowRules.chosen")}` : TranslationService.tr("settings.windowRules.choose")
            Accessible.name: `${entry.modelData.name}: ${text}`
            onClicked: {
                if (entry.monitor)
                    root.error = HyprlandImportService.tryMonitor(entry.modelData.id) === "" ? "" : TranslationService.tr("settings.displays.failed");
                else
                    root.chosen = entry.picked ? root.chosen.filter(id => id !== entry.modelData.id) : root.chosen.concat([entry.modelData.id]);
            }
        }
    }
}
