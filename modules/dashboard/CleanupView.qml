pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.system
import qs.services.theme
import "../../services/system/cleanupLogic.js" as Logic

// Subpanel of the dashboard (COMPONENT_SPECS.md §42, P7-001; the first of two
// looks, user decision 2026-12-28): what can be freed as a number, the disk as
// a thin bar, the map of squares, and the categories by level. Nothing is
// chosen when it opens. Pointing at a category lights its squares and the
// other way round. CleanupService asks and cleans.
Flickable {
    id: root

    readonly property var items: Logic.ordered(CleanupService.items)
    // { id: true }.
    property var chosen: ({})
    readonly property var selection: root.items.filter(i => root.chosen[i.id] === true && i.state === "ready")
    property string hoveredRow: ""
    property string error: ""
    readonly property string lit: map.hoveredId !== "" ? map.hoveredId : root.hoveredRow
    readonly property bool cleaning: CleanupService.cleaning

    implicitHeight: content.height
    contentWidth: root.width
    contentHeight: content.height
    boundsBehavior: Flickable.StopAtBounds
    clip: root.contentHeight > root.height

    function choose(ids: var, on: bool) {
        const next = Object.assign({}, root.chosen);
        for (const id of ids)
            next[id] = on;
        root.chosen = next;
        root.error = "";
    }

    function clean() {
        const key = CleanupService.requestClean(root.selection.map(i => i.id));
        root.error = key === "" ? "" : TranslationService.tr(key);
        // Only a terminal opened: it must not stay behind the panel.
        if (key === "" && PanelService.dialog === null)
            PanelService.close("");
    }

    // Not again each time the pointer passes over the widget.
    Component.onCompleted: CleanupService.refresh(30000)

    Connections {
        target: CleanupService

        // What was cleaned is not chosen again by itself.
        function onCleaningChanged() {
            if (!CleanupService.cleaning)
                root.chosen = {};
        }
    }

    SmoothNumber {
        id: shown

        target: root.cleaning ? CleanupService.freed : CleanupService.total
        running: root.visible
    }

    Column {
        id: content

        width: root.width
        spacing: ThemeService.spacing

        Item {
            width: parent.width
            height: Math.max(number.height, again.height)

            TextLabel {
                id: number

                size: "display"
                mono: true
                font.weight: Font.DemiBold
                text: CleanupService.status === "ready" || root.cleaning ? CleanupService.formatSize(shown.value) : "…"
            }

            TextLabel {
                anchors.left: number.right
                anchors.leftMargin: ThemeService.spacing
                anchors.right: again.left
                anchors.baseline: number.baseline
                elide: Text.ElideRight
                tone: "muted"
                text: TranslationService.tr(root.cleaning ? "cleanup.freedNow" : "cleanup.canFree")
            }

            IconButton {
                id: again

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                icon: "refresh"
                iconSize: "md"
                enabled: !CleanupService.scanning && !root.cleaning
                label: TranslationService.tr("cleanup.scan")
                onClicked: CleanupService.scan()
            }
        }

        // The whole disk: used, and of that what can be freed.
        CleanupBar {
            visible: CleanupService.disk !== null
            width: parent.width
        }

        TextLabel {
            visible: CleanupService.disk !== null
            width: parent.width
            size: "sm"
            tone: "muted"
            text: CleanupService.disk === null ? "" : TranslationService.tr("cleanup.disk", {
                used: CleanupService.formatSize(CleanupService.disk.used), size: CleanupService.formatSize(CleanupService.disk.size) })
        }

        CleanupMap {
            id: map

            width: parent.width
            items: root.items
            highlighted: root.cleaning ? "" : root.lit
        }

        Note {
            size: "sm"
            text: root.items.length > 0 ? TranslationService.tr("cleanup.square", { size: CleanupService.formatSize(map.unit) })
                : CleanupService.status === "error" ? TranslationService.tr("cleanup.failed")
                : CleanupService.status === "ready" ? TranslationService.tr("cleanup.empty") : TranslationService.tr("cleanup.scanning")
        }

        Repeater {
            model: ["safe", "deep"]

            Column {
                id: level

                required property string modelData
                readonly property var items: root.items.filter(i => i.level === level.modelData)
                readonly property var ready: level.items.filter(i => i.state === "ready").map(i => i.id)
                readonly property bool whole: level.ready.length > 0 && level.ready.every(id => root.chosen[id] === true)

                width: content.width
                visible: level.items.length > 0

                Item {
                    width: parent.width
                    height: all.height + ThemeService.spacingSm

                    TextLabel {
                        anchors.verticalCenter: all.verticalCenter
                        anchors.left: parent.left
                        anchors.right: all.left
                        elide: Text.ElideRight
                        size: "sm"
                        tone: "muted"
                        text: TranslationService.tr(`cleanup.level.${level.modelData}`)
                    }

                    ActionButton {
                        id: all

                        anchors.right: parent.right
                        enabled: level.ready.length > 0 && !root.cleaning
                        text: TranslationService.tr(level.whole ? "cleanup.none" : "cleanup.all")
                        Accessible.name: `${text}: ${TranslationService.tr(`cleanup.level.${level.modelData}`)}`
                        onClicked: root.choose(level.ready, !level.whole)
                    }
                }

                Repeater {
                    // By name, so that a new measurement keeps the rows.
                    model: level.items.map(i => i.id)

                    CleanupRow {
                        id: row

                        required property string modelData

                        width: level.width
                        item: level.items.find(i => i.id === row.modelData) ?? { id: row.modelData, level: "", owner: "", state: "busy", bytes: 0 }
                        swatch: map.colorOf(row.modelData)
                        chosen: root.chosen[row.modelData] === true && row.available
                        lit: root.lit === row.modelData
                        enabled: !root.cleaning
                        onToggled: root.choose([row.modelData], root.chosen[row.modelData] !== true)
                        onHoveredChanged: {
                            if (row.hovered)
                                root.hoveredRow = row.modelData;
                            else if (root.hoveredRow === row.modelData)
                                root.hoveredRow = "";
                        }
                    }
                }
            }
        }

        Note {
            tone: "normal"
            text: !root.cleaning && CleanupService.freed > 0 ? TranslationService.tr("cleanup.done", { size: CleanupService.formatSize(CleanupService.freed) }) : ""
        }

        Note {
            text: root.error !== "" ? root.error : CleanupService.error !== "" ? TranslationService.tr(CleanupService.error) : ""
        }

        ActionButton {
            visible: root.items.length > 0
            width: parent.width
            emphasized: root.selection.length > 0
            enabled: root.selection.length > 0
            busy: root.cleaning
            text: root.selection.length === 0 ? TranslationService.tr("cleanup.choose")
                : TranslationService.tr("cleanup.free", { size: CleanupService.formatSize(Logic.sum(root.selection)) })
            onClicked: root.clean()
        }

        CleanupSection {
            width: parent.width
            title: TranslationService.tr("cleanup.large.title")
            note: CleanupService.large !== null && CleanupService.large.length > 0 ? CleanupService.formatSize(Logic.sum(CleanupService.large)) : ""
            onExpandedChanged: {
                if (expanded)
                    CleanupService.findLarge();
            }

            CleanupLargeFiles {
                width: parent.width
            }
        }

        CleanupSection {
            width: parent.width
            title: TranslationService.tr("cleanup.history.title")

            CleanupHistory {
                width: parent.width
            }
        }
    }

    component Note: TextLabel {
        width: content.width
        visible: text !== ""
        wrapMode: Text.Wrap
        tone: "muted"
    }
}
