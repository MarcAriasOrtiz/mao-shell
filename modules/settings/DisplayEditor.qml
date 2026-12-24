pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.config
import qs.services.hyprland
import qs.services.theme
import "../../services/hyprland/monitorLogic.js" as Logic

// The displays (P5-031, settings field kind "displays"): each connected
// monitor with the resolutions and refresh rates it offers, its scale,
// rotation and, with several monitors, position. Choices are a draft until
// "Apply", which puts them on trial (MonitorService.tryChange); the question
// that keeps them is modules/displays. Nothing is saved from here.
Column {
    id: root

    // key -> { mode, scale, x, y, transform } chosen and not applied yet.
    property var drafts: ({})
    property var errors: ({})

    spacing: ThemeService.spacingLg

    function setDraft(key: string, change: var) {
        const all = Object.assign({}, root.drafts);
        all[key] = Object.assign({}, all[key], change);
        root.drafts = all;
        root.setError(key, "");
    }

    function dropDraft(key: string) {
        const all = Object.assign({}, root.drafts);
        delete all[key];
        root.drafts = all;
        root.setError(key, "");
    }

    function setError(key: string, error: string) {
        const all = Object.assign({}, root.errors);
        all[key] = error;
        root.errors = all;
    }

    Component.onCompleted: MonitorService.refresh()

    // Kept or gone back: what the monitor has now is the starting point.
    Connections {
        target: MonitorService

        function onTrialChanged() {
            if (MonitorService.trial === null)
                root.drafts = ({});
        }
    }

    TextLabel {
        visible: MonitorService.monitors.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("settings.displays.none")
    }

    Repeater {
        model: MonitorService.monitors

        MonitorCard {}
    }

    component Group: Column {
        id: group

        property string title: ""
        default property alias content: holder.data

        width: parent?.width ?? 0
        spacing: ThemeService.spacingSm

        TextLabel {
            size: "sm"
            tone: "muted"
            text: group.title
        }

        Item {
            id: holder

            width: parent.width
            height: childrenRect.height
        }
    }

    component MonitorCard: Column {
        id: card

        required property var modelData
        readonly property var monitor: card.modelData
        readonly property var draft: root.drafts[card.monitor.key] ?? ({})
        readonly property bool usable: !card.monitor.disabled && !card.monitor.mirrored && card.monitor.mode !== ""
        // What would be applied: the draft over what it has now.
        readonly property var next: Logic.changed(card.monitor, card.draft)
        readonly property var shown: card.next.setting ?? Logic.settingOf(card.monitor)
        readonly property var mode: Logic.parseMode(card.shown?.mode)
        readonly property var sizes: Logic.resolutions(card.monitor.modes)
        readonly property var rates: card.sizes.find(s => s.width === card.mode?.width && s.height === card.mode?.height)?.rates ?? []
        readonly property bool changed: card.next.setting !== null && !Logic.matches(card.monitor, card.next.setting)
        readonly property bool kept: MonitorService.kept.some(s => s.key === card.monitor.key)

        width: root.width
        spacing: ThemeService.spacingMd

        Row {
            width: parent.width
            spacing: ThemeService.spacingMd

            Icon {
                id: monitorIcon

                anchors.verticalCenter: parent.verticalCenter
                name: "monitor"
                size: "lg"
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - monitorIcon.width - parent.spacing

                TextLabel {
                    width: parent.width
                    elide: Text.ElideRight
                    font.bold: true
                    text: card.monitor.description === "" ? card.monitor.name : `${card.monitor.name} · ${card.monitor.description}`
                }

                TextLabel {
                    width: parent.width
                    wrapMode: Text.Wrap
                    size: "sm"
                    tone: "muted"
                    text: card.monitor.disabled ? TranslationService.tr("settings.displays.disabled")
                        : card.monitor.mirrored ? TranslationService.tr("settings.displays.mirrored")
                        : card.monitor.mode === "" ? TranslationService.tr("settings.displays.fixed")
                        : TranslationService.tr(card.kept ? "settings.displays.nowKept" : "settings.displays.now", { mode: Logic.modeLabel(card.monitor.mode), scale: Math.round(card.monitor.scale * 100) })
                }
            }
        }

        Group {
            visible: card.usable
            title: TranslationService.tr("settings.displays.resolution")

            ChoiceChips {
                width: parent.width
                options: card.sizes.map(s => ({ value: s.size, text: `${s.width} × ${s.height}` }))
                selected: card.mode === null ? "" : `${card.mode.width}x${card.mode.height}`
                onChosen: size => root.setDraft(card.monitor.key, { mode: Logic.modeForSize(card.monitor.modes, size, card.mode?.refresh ?? 60), scale: undefined })
            }
        }

        Group {
            visible: card.usable
            title: TranslationService.tr("settings.displays.rate")

            ChoiceChips {
                width: parent.width
                options: card.rates.map(r => ({ value: r.mode, text: `${r.refresh} Hz` }))
                selected: card.shown?.mode ?? ""
                onChosen: mode => root.setDraft(card.monitor.key, { mode: mode })
            }
        }

        Group {
            visible: card.usable
            title: TranslationService.tr("settings.displays.scale")

            ChoiceChips {
                width: parent.width
                options: Logic.scalesFor(card.shown?.mode).map(s => ({ value: s.toFixed(4), text: `${Math.round(s * 100)} %` }))
                selected: Logic.nearestScale(card.shown?.mode, card.shown?.scale ?? 1).toFixed(4)
                onChosen: value => root.setDraft(card.monitor.key, { scale: Number(value) })
            }
        }

        Group {
            visible: card.usable
            title: TranslationService.tr("settings.displays.rotation")

            ChoiceChips {
                width: parent.width
                options: [0, 1, 2, 3].concat((card.shown?.transform ?? 0) > 3 ? [card.shown.transform] : [])
                    .map(t => ({ value: String(t), text: TranslationService.tr(`settings.displays.rotation.${Math.min(t, 4)}`) }))
                selected: String(card.shown?.transform ?? 0)
                onChosen: value => root.setDraft(card.monitor.key, { transform: Number(value) })
            }
        }

        // Where it is among the others: pointless with one monitor.
        Group {
            visible: card.usable && MonitorService.monitors.length > 1
            title: TranslationService.tr("settings.displays.position")

            Row {
                spacing: ThemeService.spacingSm

                PositionField {
                    axis: "x"
                    value: card.shown?.x ?? 0
                    onRequested: value => root.setDraft(card.monitor.key, { x: value })
                }

                PositionField {
                    axis: "y"
                    value: card.shown?.y ?? 0
                    onRequested: value => root.setDraft(card.monitor.key, { y: value })
                }
            }
        }

        TextLabel {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.Wrap
            size: "sm"
            color: ThemeService.error
            text: root.errors[card.monitor.key] ?? ""
        }

        Flow {
            visible: card.usable
            width: parent.width
            spacing: ThemeService.spacingSm

            ActionButton {
                emphasized: true
                enabled: card.changed && MonitorService.trial === null
                text: TranslationService.tr("settings.displays.apply")
                onClicked: {
                    const error = MonitorService.tryChange(card.monitor.key, card.next.setting);
                    root.setError(card.monitor.key, error === "" ? "" : TranslationService.tr("settings.displays.failed"));
                }
            }

            ActionButton {
                visible: card.changed
                text: TranslationService.tr("settings.displays.discard")
                onClicked: root.dropDraft(card.monitor.key)
            }

            ActionButton {
                visible: card.kept && !card.changed
                enabled: MonitorService.trial === null
                text: TranslationService.tr("settings.displays.forget")
                onClicked: {
                    const error = MonitorService.forget(card.monitor.key);
                    root.setError(card.monitor.key, error === "" ? "" : TranslationService.tr("settings.displays.failed"));
                }
            }
        }
    }

    component PositionField: Row {
        id: position

        property string axis: "x"
        property int value: 0

        signal requested(int value)

        spacing: ThemeService.spacingSm

        TextLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: position.axis.toUpperCase()
        }

        TextField {
            id: field

            width: Math.round(ThemeService.textSize * 6)
            label: `${TranslationService.tr("settings.displays.position")} ${position.axis.toUpperCase()}`
            maximumLength: 6
            onAccepted: field.commit()
            onActiveFocusChanged: if (!field.activeFocus) field.commit()

            function commit() {
                const text = field.text.trim();
                if (text !== String(position.value) && /^-?\d+$/.test(text))
                    position.requested(Number(text));
                field.text = Qt.binding(() => String(position.value));
            }

            Component.onCompleted: field.text = Qt.binding(() => String(position.value))
        }
    }
}
