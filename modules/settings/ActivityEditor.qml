pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.activity
import qs.services.applications
import qs.services.config
import qs.services.layout
import qs.services.theme
import "../../components/icons/iconLogic.js" as Icons
import "../../services/activity/activityLogic.js" as Logic
import "../../services/wallpaper/wallpaperLogic.js" as Wallpaper

// The activity profiles (P5-018, settings field kind "activities"): "None"
// and each profile with switch on, edit, move up, move down, duplicate and
// remove, then "New profile"; the profile being edited below: its name
// (renamed through ActivityService, so the rules follow), icon and parts,
// each "Leave as it is" or a choice: visual profile, bar layout, palette,
// Do Not Disturb and a launcher action run when it is switched on. Only
// asks: the owner saves `requested(list)` and updates `value`.
Column {
    id: root

    property var value: []
    property string label: ""
    property int selected: -1
    readonly property var current: root.selected >= 0 ? root.value[root.selected] ?? null : null
    property string nameError: ""

    signal requested(var list)

    spacing: ThemeService.spacingMd

    function update(changes: var) {
        if (root.current === null)
            return;
        const list = root.value.slice();
        list[root.selected] = Object.assign({}, root.current, changes);
        root.requested(list);
    }

    function moveProfile(index: int, by: int) {
        const list = root.value.slice();
        list.splice(index + by, 0, list.splice(index, 1)[0]);
        if (root.selected === index)
            root.selected = index + by;
        else if (root.selected === index + by)
            root.selected = index;
        root.requested(list);
    }

    function keep(): var {
        return { value: "", text: TranslationService.tr("settings.activity.keep") };
    }

    // What a profile changes, in a few words.
    function summary(p: var): string {
        const parts = [];
        if (p.visual)
            parts.push(TranslationService.tr(`settings.option.appearance.profile.${p.visual}`));
        if (p.layout)
            parts.push(TranslationService.tr("settings.activity.summary.layout", { name: p.layout }));
        if (p.palette)
            parts.push(TranslationService.tr(`settings.palettes.variant.${p.palette}`));
        if (p.dnd)
            parts.push(TranslationService.tr(`settings.activity.summary.dnd.${p.dnd}`));
        if (p.action)
            parts.push(ActionService.find(p.action)?.name ?? p.action);
        return parts.length === 0 ? TranslationService.tr("settings.activity.summary.nothing") : parts.join(" · ");
    }

    // "None".
    Row {
        spacing: ThemeService.spacingSm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "close"
        }

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 14)
            elide: Text.ElideRight
            text: TranslationService.tr("settings.activity.none")
        }

        ActionButton {
            anchors.verticalCenter: parent.verticalCenter
            emphasized: ActivityService.active === ""
            enabled: ActivityService.active !== ""
            text: ActivityService.active === "" ? `✓ ${TranslationService.tr("settings.activity.on")}` : TranslationService.tr("settings.activity.switch")
            onClicked: ActivityService.switchTo("")
        }
    }

    Repeater {
        model: root.value

        Row {
            id: entry

            required property var modelData
            required property int index
            readonly property bool on: Logic.sameName(ActivityService.active, entry.modelData.name)

            spacing: ThemeService.spacingSm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: entry.modelData.icon ?? "star"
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
                    tone: "muted"
                    text: root.summary(entry.modelData)
                }
            }

            ActionButton {
                anchors.verticalCenter: parent.verticalCenter
                emphasized: entry.on
                text: entry.on ? `✓ ${TranslationService.tr("settings.activity.on")}` : TranslationService.tr("settings.activity.switch")
                onClicked: {
                    if (!entry.on)
                        ActivityService.switchTo(entry.modelData.name);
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
                    root.nameError = "";
                }
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-up"
                iconSize: "normal"
                enabled: entry.index > 0
                label: `${TranslationService.tr("settings.widgets.up")}: ${entry.modelData.name}`
                onClicked: root.moveProfile(entry.index, -1)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-down"
                iconSize: "normal"
                enabled: entry.index < root.value.length - 1
                label: `${TranslationService.tr("settings.widgets.down")}: ${entry.modelData.name}`
                onClicked: root.moveProfile(entry.index, 1)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "plus"
                iconSize: "normal"
                enabled: root.value.length < Logic.MAX_PROFILES
                label: `${TranslationService.tr("settings.activity.duplicate")}: ${entry.modelData.name}`
                onClicked: {
                    const copy = Object.assign({}, entry.modelData, {
                        name: Logic.freeName(root.value, TranslationService.tr("settings.activity.copyOf", { name: entry.modelData.name }))
                    });
                    const list = root.value.slice();
                    list.splice(entry.index + 1, 0, copy);
                    root.requested(list);
                    root.selected = entry.index + 1;
                }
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
        visible: root.value.length < Logic.MAX_PROFILES
        text: `+ ${TranslationService.tr("settings.activity.add")}`
        onClicked: {
            root.requested(root.value.concat([{
                name: Logic.freeName(root.value, TranslationService.tr("settings.activity.newName")),
                icon: "star", visual: "", layout: "", palette: "", dnd: "", action: ""
            }]));
            root.selected = root.value.length;
        }
    }

    // The profile being edited.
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

            TextField {
                id: nameField

                width: Math.min(editor.width, 280)
                label: TranslationService.tr("settings.actions.name")
                placeholder: TranslationService.tr("settings.actions.name")
                maximumLength: Logic.MAX_NAME
                error: root.nameError
                text: root.current?.name ?? ""
                onEdited: renameTimer.restart()
                onAccepted: renameTimer.triggered()

                Timer {
                    id: renameTimer

                    interval: 700
                    onTriggered: {
                        if (root.current === null || nameField.text.trim() === root.current.name)
                            return;
                        const e = ActivityService.rename(root.current.name, nameField.text);
                        root.nameError = e === "" ? "" : TranslationService.tr(e);
                    }
                }
            }

            TextLabel {
                text: TranslationService.tr("settings.activity.visual")
                font.weight: Font.DemiBold
            }

            ChoiceChips {
                width: parent.width
                options: [root.keep()].concat(Logic.VISUALS.map(v => ({ value: v, text: TranslationService.tr(`settings.option.appearance.profile.${v}`) })))
                selected: root.current?.visual ?? ""
                onChosen: value => root.update({ visual: value })
            }

            TextLabel {
                text: TranslationService.tr("settings.activity.layout")
                font.weight: Font.DemiBold
            }

            ChoiceChips {
                width: parent.width
                options: [root.keep()].concat(LayoutService.profiles.filter(p => p.valid).map(p => ({ value: p.name, text: p.name })))
                selected: root.current?.layout ?? ""
                onChosen: value => root.update({ layout: value })
            }

            TextLabel {
                visible: LayoutService.profiles.length === 0
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.activity.noLayouts")
            }

            TextLabel {
                text: TranslationService.tr("settings.activity.palette")
                font.weight: Font.DemiBold
            }

            ChoiceChips {
                width: parent.width
                options: [root.keep()].concat(Wallpaper.VARIANTS.map(v => ({ value: v.id, text: TranslationService.tr(`settings.palettes.variant.${v.id}`) })))
                selected: root.current?.palette ?? ""
                onChosen: value => root.update({ palette: value })
            }

            TextLabel {
                text: TranslationService.tr("settings.activity.dnd")
                font.weight: Font.DemiBold
            }

            ChoiceChips {
                width: parent.width
                options: [root.keep(), { value: "on", text: TranslationService.tr("settings.activity.summary.dnd.on") }, { value: "off", text: TranslationService.tr("settings.activity.summary.dnd.off") }]
                selected: root.current?.dnd ?? ""
                onChosen: value => root.update({ dnd: value })
            }

            TextLabel {
                text: TranslationService.tr("settings.activity.action")
                font.weight: Font.DemiBold
            }

            ChoiceChips {
                width: parent.width
                options: [{ value: "", text: TranslationService.tr("settings.activity.noAction") }].concat(ActionService.actions.map(a => ({ value: a.keyword, text: a.name })))
                selected: root.current?.action ?? ""
                onChosen: value => root.update({ action: value })
            }

            // The actions are made in Settings → Launcher → Actions; one can
            // open several applications.
            TextLabel {
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr(ActionService.actions.length === 0 ? "settings.activity.noActions" : "settings.activity.actionHint")
            }

            ActionButton {
                text: TranslationService.tr("settings.activity.editActions")
                onClicked: SettingsService.openSection("launcher", "launcher.actions")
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
        }
    }
}
