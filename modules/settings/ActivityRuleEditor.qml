pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.activity
import qs.services.applications
import qs.services.config
import qs.services.theme
import "../../services/activity/activityLogic.js" as Logic

// The activity rules (P5-018, settings field kind "activityRules"): each
// rule on or off, its application, its profile and whether the previous
// profile comes back when the application closes; the first rule wins, so
// they move up and down. A new rule is added off: the user turns it on.
// Only asks: the owner saves `requested(list)` and updates `value`.
Column {
    id: root

    property var value: []
    property string label: ""
    // The new rule.
    property string app: ""
    property string profile: ""
    property bool restore: true

    signal requested(var list)

    spacing: ThemeService.spacingMd

    function update(index: int, changes: var) {
        const list = root.value.slice();
        list[index] = Object.assign({}, list[index], changes);
        root.requested(list);
    }

    function moveRule(index: int, by: int) {
        const list = root.value.slice();
        list.splice(index + by, 0, list.splice(index, 1)[0]);
        root.requested(list);
    }

    // Applications to choose from: the open ones first, then the installed
    // ones that match what is typed.
    readonly property var suggestions: {
        const q = appField.text.trim().toLowerCase();
        const open = Array.from(new Set(ActivityService.openApps.filter(id => id !== ""))).map(id => ({ id: id, name: ApplicationService.applicationName(id) || id }));
        const installed = q === "" ? [] : ApplicationService.search(appField.text).slice(0, 6).map(a => ({ id: a.id.replace(/\.desktop$/, ""), name: a.name }));
        const all = open.filter(a => q === "" || a.id.toLowerCase().includes(q) || a.name.toLowerCase().includes(q)).concat(installed);
        return all.filter((a, i) => all.findIndex(b => b.id === a.id) === i).slice(0, 8);
    }

    TextLabel {
        visible: root.value.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.activity.rules.none")
    }

    Repeater {
        model: root.value

        Row {
            id: rule

            required property var modelData
            required property int index
            readonly property bool known: ActivityService.find(rule.modelData.profile) !== null

            spacing: ThemeService.spacingSm

            Toggle {
                anchors.verticalCenter: parent.verticalCenter
                label: `${rule.modelData.app} → ${rule.modelData.profile}`
                checked: rule.modelData.enabled === true
                onRequested: value => root.update(rule.index, { enabled: value })
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 16)

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    text: `${ApplicationService.applicationName(rule.modelData.app) || rule.modelData.app} → ${rule.modelData.profile}`
                }

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    size: "sm"
                    tone: "muted"
                    color: rule.known ? ThemeService.textMuted : ThemeService.warning
                    text: !rule.known ? TranslationService.tr("settings.activity.rules.unknown")
                        : TranslationService.tr(rule.modelData.restore !== false ? "settings.activity.rules.restores" : "settings.activity.rules.stays")
                }
            }

            ActionButton {
                anchors.verticalCenter: parent.verticalCenter
                text: TranslationService.tr(rule.modelData.restore !== false ? "settings.activity.rules.noRestore" : "settings.activity.rules.restore")
                onClicked: root.update(rule.index, { restore: rule.modelData.restore === false })
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-up"
                iconSize: "normal"
                enabled: rule.index > 0
                label: TranslationService.tr("settings.widgets.up")
                onClicked: root.moveRule(rule.index, -1)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-down"
                iconSize: "normal"
                enabled: rule.index < root.value.length - 1
                label: TranslationService.tr("settings.widgets.down")
                onClicked: root.moveRule(rule.index, 1)
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "close"
                iconSize: "normal"
                label: TranslationService.tr("settings.apps.remove")
                onClicked: root.requested(root.value.filter((_, i) => i !== rule.index))
            }
        }
    }

    // A new rule.
    Rectangle {
        visible: root.value.length < Logic.MAX_RULES && ActivityService.profiles.length > 0
        width: parent.width
        height: adder.implicitHeight + 2 * ThemeService.spacingLg
        radius: ThemeService.radius
        color: ThemeService.surfaceElevated
        border.width: 1
        border.color: ThemeService.border

        Column {
            id: adder

            x: ThemeService.spacingLg
            y: ThemeService.spacingLg
            width: parent.width - 2 * ThemeService.spacingLg
            spacing: ThemeService.spacingMd

            TextLabel {
                text: TranslationService.tr("settings.activity.rules.add")
                font.weight: Font.DemiBold
            }

            TextField {
                id: appField

                width: Math.min(adder.width, 360)
                label: TranslationService.tr("settings.activity.rules.app")
                placeholder: TranslationService.tr("settings.activity.rules.app")
                maximumLength: 200
                onEdited: root.app = appField.text.trim()
            }

            ChoiceChips {
                width: parent.width
                options: root.suggestions.map(a => ({ value: a.id, text: a.name === a.id ? a.id : `${a.name} (${a.id})` }))
                selected: root.app
                onChosen: value => {
                    root.app = value;
                    appField.text = value;
                }
            }

            TextLabel {
                text: TranslationService.tr("settings.activity.rules.profile")
                font.weight: Font.DemiBold
            }

            ChoiceChips {
                width: parent.width
                options: ActivityService.profiles.map(p => ({ value: p.name, text: p.name }))
                selected: root.profile
                onChosen: value => root.profile = value
            }

            Toggle {
                width: parent.width
                text: TranslationService.tr("settings.activity.rules.restoreLabel")
                checked: root.restore
                onRequested: value => root.restore = value
            }

            ActionButton {
                emphasized: true
                enabled: root.app !== "" && root.profile !== ""
                text: TranslationService.tr("settings.activity.rules.addButton")
                onClicked: {
                    root.requested(root.value.concat([{ app: root.app, profile: root.profile, restore: root.restore, enabled: false }]));
                    root.app = "";
                    appField.text = "";
                    root.profile = "";
                    root.restore = true;
                }
            }

            TextLabel {
                width: parent.width
                wrapMode: Text.Wrap
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.activity.rules.offHint")
            }
        }
    }
}
