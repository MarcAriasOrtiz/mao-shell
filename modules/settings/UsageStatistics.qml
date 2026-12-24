pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.theme
import qs.services.usage
import "../../core/widgetRegistry.js" as Registry
import "../../services/applications/actionLogic.js" as Actions
import "../../services/usage/usageLogic.js" as Usage

// The usage statistics in Settings (P5-020, COMPONENT_SPECS.md §33, settings
// field kind "statistics"): the period (this session, 7 days, 30 days, all),
// the screen time (the session's length and the time in use, the break time
// with the screen locked, then each application's time) and the most used applications, actions and panels
// with their counts, each with a bar as long as its share of the first. "Clear history" asks once more in place
// before UsageService.clear() (which also clears the launcher's counts).
// Read only otherwise; collection is turned off by the usage.enabled switch.
Column {
    id: root

    property string period: "session"
    property bool confirming: false
    readonly property int maxRows: 8
    // Now, every minute while shown, for the session's length.
    property real now: Date.now()
    // UsageService.revision makes these follow new counts.
    readonly property int usedSeconds: UsageService.revision >= 0 ? UsageService.sum("time", root.period) : 0
    readonly property int restSeconds: UsageService.revision >= 0 ? UsageService.sum("rest", root.period) : 0
    readonly property var sections: UsageService.revision >= 0 ? ["time", "app", "action", "panel"].map(kind => ({
            kind: kind,
            rows: UsageService.top(kind, root.period, root.maxRows)
        })) : []

    spacing: ThemeService.spacingLg

    Timer {
        interval: 60000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    function durationText(seconds: real): string {
        return UsageService.durationText(seconds, false);
    }

    // A row's name in the user's language.
    function nameOf(kind: string, id: string): string {
        if (kind === "app" || kind === "time")
            return ApplicationService.applicationName(id) || id;
        if (kind === "action") {
            if (id.startsWith("custom:"))
                return ActionService.find(id.slice(7))?.name ?? id.slice(7);
            const l = Actions.label(id);
            if (l.key === "")
                return id;
            const params = Object.assign({}, l.params);
            for (const k of Object.keys(l.paramKeys))
                params[k] = TranslationService.tr(l.paramKeys[k]);
            return TranslationService.tr(l.key, params);
        }
        const key = { launcher: "settings.section.launcher", "power-menu": "settings.section.powerMenu", wallpapers: "settings.section.wallpaper", dashboard: "settings.widget.dashboard" }[id]
            ?? (Registry.WIDGETS.some(w => w.type === id) ? `settings.widget.${id}` : "");
        return key === "" ? id : TranslationService.tr(key);
    }

    SegmentedChoice {
        width: Math.min(implicitWidth, parent.width)
        label: TranslationService.tr("settings.usage.period")
        options: ["session", "7", "30", "all"].map(p => ({ value: p, text: TranslationService.tr(`settings.usage.period.${p}`) }))
        selected: root.period
        onChosen: value => root.period = value
    }

    TextLabel {
        visible: !UsageService.enabled
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.usage.off")
    }

    // The screen time of the period: the session's length (session only)
    // and the time in use.
    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        size: "lg"
        font.weight: Font.DemiBold
        text: root.period === "session" && UsageService.sessionStart > 0
            ? TranslationService.tr("settings.usage.sessionLine", { length: root.durationText((root.now - UsageService.sessionStart) / 1000), used: root.durationText(root.usedSeconds) })
            : TranslationService.tr("settings.usage.usedLine", { used: root.durationText(root.usedSeconds) })
    }

    // Break time: the screen locked.
    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: TranslationService.tr("usage.restLine", { rest: root.durationText(root.restSeconds) })
    }

    Repeater {
        model: root.sections

        Column {
            id: section

            required property var modelData
            readonly property int most: section.modelData.rows.length > 0 ? section.modelData.rows[0].count : 1

            width: root.width
            spacing: ThemeService.spacingSm

            TextLabel {
                text: TranslationService.tr(`settings.usage.kind.${section.modelData.kind}`)
                font.weight: Font.DemiBold
            }

            TextLabel {
                visible: section.modelData.rows.length === 0
                size: "sm"
                tone: "muted"
                text: TranslationService.tr("settings.usage.none")
            }

            Repeater {
                model: section.modelData.rows

                Item {
                    id: row

                    required property var modelData

                    width: section.width
                    height: Math.round(ThemeService.textSize * 1.9)

                    Accessible.role: Accessible.StaticText
                    Accessible.name: `${name.text}: ${count.text}`

                    // The share of the most used one, behind the text.
                    Rectangle {
                        width: Math.max(ThemeService.radius, Math.round(row.width * row.modelData.count / section.most))
                        height: row.height
                        radius: ThemeService.radius
                        color: ThemeService.primary
                        opacity: 0.18
                    }

                    TextLabel {
                        id: name

                        x: ThemeService.spacingSm
                        width: row.width - count.width - 3 * ThemeService.spacingSm
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.nameOf(section.modelData.kind, row.modelData.id)
                    }

                    TextLabel {
                        id: count

                        anchors.right: parent.right
                        anchors.rightMargin: ThemeService.spacingSm
                        anchors.verticalCenter: parent.verticalCenter
                        mono: true
                        font.weight: Font.DemiBold
                        text: section.modelData.kind === "time" ? root.durationText(row.modelData.count)
                            : TranslationService.tr("settings.usage.times", { count: row.modelData.count })
                    }
                }
            }
        }
    }

    Row {
        spacing: ThemeService.spacingMd

        ActionButton {
            destructive: true
            emphasized: root.confirming
            text: TranslationService.tr(root.confirming ? "settings.usage.clearSure" : "settings.usage.clear")
            onClicked: {
                if (!root.confirming) {
                    root.confirming = true;
                    return;
                }
                root.confirming = false;
                UsageService.clear();
            }
        }

        ActionButton {
            visible: root.confirming
            text: TranslationService.tr("settings.usage.cancel")
            onClicked: root.confirming = false
        }
    }

    TextLabel {
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.usage.local")
    }
}
