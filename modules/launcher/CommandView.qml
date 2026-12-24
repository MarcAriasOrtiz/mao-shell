pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.theme

// The launcher's command mode output (COMPONENT_SPECS.md §19.5): each command
// with its standard output, its standard error and how it ended, newest at
// the bottom, scrolled to the end when it changes. Plain text only: escape
// sequences are removed by the service.
Item {
    id: root

    property real maxHeight: Math.round(400 * ThemeService.uiScale)

    implicitHeight: Math.min(root.maxHeight, Math.max(hint.implicitHeight, column.height))

    function endText(entry: var): string {
        if (entry.outcome === "running")
            return TranslationService.tr("launcher.cmd.running");
        if (entry.outcome === "refused")
            return TranslationService.tr(entry.stderr, { word: entry.detail ?? "" });
        if (entry.outcome === "timeout")
            return TranslationService.tr("launcher.cmd.timeout");
        if (entry.outcome === "cancelled")
            return TranslationService.tr("launcher.cmd.cancelled");
        if (entry.outcome === "unavailable" || (entry.outcome === "failed" && entry.exitCode < 0))
            return TranslationService.tr(entry.stderr);
        return TranslationService.tr("launcher.cmd.exit", { code: entry.exitCode });
    }

    TextLabel {
        id: hint

        visible: CommandModeService.entries.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        size: "sm"
        tone: "muted"
        text: TranslationService.tr("launcher.cmd.hint", { commands: CommandModeService.allowed.join(", ") })
    }

    Flickable {
        id: scroll

        anchors.fill: parent
        contentWidth: width
        contentHeight: column.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        onContentHeightChanged: scroll.contentY = Math.max(0, scroll.contentHeight - scroll.height)

        Column {
            id: column

            width: scroll.width
            spacing: ThemeService.spacingMd

            Repeater {
                model: CommandModeService.entries

                Column {
                    id: entry

                    required property var modelData
                    readonly property bool failed: entry.modelData.outcome !== "ok" && entry.modelData.outcome !== "running"

                    width: column.width
                    spacing: 2

                    TextLabel {
                        width: parent.width
                        mono: true
                        font.bold: true
                        elide: Text.ElideRight
                        text: `$ ${entry.modelData.command}`
                    }

                    TextLabel {
                        visible: entry.modelData.stdout !== ""
                        width: parent.width
                        mono: true
                        size: "sm"
                        wrapMode: Text.WrapAnywhere
                        elide: Text.ElideNone
                        text: entry.modelData.stdout.replace(/\n$/, "")
                    }

                    TextLabel {
                        visible: entry.modelData.stderr !== "" && entry.modelData.outcome !== "refused" && entry.modelData.outcome !== "unavailable" && entry.modelData.exitCode >= 0
                        width: parent.width
                        mono: true
                        size: "sm"
                        wrapMode: Text.WrapAnywhere
                        elide: Text.ElideNone
                        color: ThemeService.error
                        text: entry.modelData.stderr.replace(/\n$/, "")
                    }

                    TextLabel {
                        width: parent.width
                        size: "sm"
                        wrapMode: Text.Wrap
                        color: entry.failed || (entry.modelData.outcome === "ok" && entry.modelData.exitCode !== 0) ? ThemeService.error : ThemeService.textMuted
                        text: root.endText(entry.modelData) + (entry.modelData.truncated ? ` · ${TranslationService.tr("launcher.cmd.truncated")}` : "")
                    }
                }
            }
        }
    }
}
