pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.indicators
import qs.components.text
import qs.services.config
import qs.services.system
import qs.services.theme
import "performanceLogic.js" as Logic

// Performance dashboard (COMPONENT_SPECS.md §10.2), information only. Values
// that are not available are hidden. It consumes the metrics while it exists.
Column {
    id: root

    readonly property int contentWidth: Math.round(380 * ThemeService.uiScale)
    readonly property var cpuTemperature: Logic.temperature(SystemMetricsService.temperatures, "cpu")
    readonly property var disks: SystemMetricsService.temperatures.filter(t => t.kind === "disk" && Logic.isNumber(t.celsius))

    width: root.contentWidth
    spacing: ThemeService.spacingLg

    function percent(value): string {
        return Logic.isNumber(value) ? `${Math.round(value)} %` : "";
    }

    MetricsConsumer {
        active: true
    }

    // Icon, title, detail (muted) and value, over a meter.
    component Section: Column {
        id: section

        property string icon: ""
        property string title: ""
        property string detail: ""
        property string value: ""
        property real level: 0

        width: root.contentWidth
        spacing: ThemeService.spacingSm

        Item {
            width: parent.width
            height: sectionTitle.height

            Icon {
                id: sectionIcon

                anchors.verticalCenter: parent.verticalCenter
                name: section.icon
            }

            TextLabel {
                id: sectionTitle

                anchors.left: sectionIcon.right
                anchors.leftMargin: ThemeService.spacing
                width: Math.min(implicitWidth, parent.width - sectionIcon.width - sectionValue.width - sectionDetail.width - 3 * ThemeService.spacing)
                text: section.title
                font.bold: true
            }

            TextLabel {
                id: sectionDetail

                anchors.left: sectionTitle.right
                anchors.leftMargin: ThemeService.spacing
                anchors.baseline: sectionTitle.baseline
                text: section.detail
                size: "sm"
                tone: "muted"
                mono: true
            }

            TextLabel {
                id: sectionValue

                anchors.right: parent.right
                text: section.value
                mono: true
            }
        }

        Meter {
            width: parent.width
            value: section.level
            label: `${section.title} ${section.value}`
        }
    }

    // A label and its value.
    component Fact: Item {
        id: fact

        property string label: ""
        property string value: ""

        visible: fact.value !== ""
        width: root.contentWidth
        height: factLabel.height

        TextLabel {
            id: factLabel

            anchors.left: parent.left
            anchors.right: factValue.left
            anchors.rightMargin: ThemeService.spacing
            text: fact.label
            size: "sm"
            tone: "muted"
        }

        TextLabel {
            id: factValue

            anchors.right: parent.right
            text: fact.value
            size: "sm"
            mono: true
        }
    }

    Column {
        spacing: ThemeService.spacing
        visible: Logic.isNumber(SystemMetricsService.cpuUsage)

        Section {
            icon: "cpu"
            title: TranslationService.tr("performance.cpu")
            detail: Logic.celsius(root.cpuTemperature)
            value: root.percent(SystemMetricsService.cpuUsage)
            level: (SystemMetricsService.cpuUsage ?? 0) / 100
        }

        Row {
            id: cores

            readonly property int count: SystemMetricsService.coreUsage.length

            visible: cores.count > 1
            spacing: 4

            Repeater {
                model: cores.count

                delegate: Meter {
                    required property int index

                    vertical: true
                    animated: false
                    width: Math.max(2, (root.contentWidth - (cores.count - 1) * cores.spacing) / cores.count)
                    height: Math.round(40 * ThemeService.uiScale)
                    radius: Math.min(width / 2, ThemeService.radiusSm)
                    value: (SystemMetricsService.coreUsage[index]?.usage ?? 0) / 100
                    label: TranslationService.tr("performance.core", { number: SystemMetricsService.coreUsage[index]?.core ?? index, percent: Math.round(SystemMetricsService.coreUsage[index]?.usage ?? 0) })
                }
            }
        }
    }

    Column {
        spacing: ThemeService.spacing
        visible: SystemMetricsService.memory !== null

        Section {
            icon: "memory"
            title: TranslationService.tr("performance.memory")
            value: root.percent(SystemMetricsService.memory?.usedPercent)
            level: (SystemMetricsService.memory?.usedPercent ?? 0) / 100
        }

        Fact {
            label: TranslationService.tr("performance.used")
            value: Logic.gib(SystemMetricsService.memory?.usedKb ?? 0, "kib", TranslationService.locale)
        }

        Fact {
            label: TranslationService.tr("performance.available")
            value: Logic.gib(SystemMetricsService.memory?.availableKb ?? 0, "kib", TranslationService.locale)
        }

        Fact {
            label: TranslationService.tr("performance.total")
            value: Logic.gib(SystemMetricsService.memory?.totalKb ?? 0, "kib", TranslationService.locale)
        }
    }

    Repeater {
        model: SystemMetricsService.gpus.length

        delegate: Column {
            id: gpuItem

            required property int index
            readonly property var gpu: SystemMetricsService.gpus[index] ?? null
            readonly property bool hasVram: Logic.isNumber(gpuItem.gpu?.memoryUsedMiB) && Logic.isNumber(gpuItem.gpu?.memoryTotalMiB) && gpuItem.gpu.memoryTotalMiB > 0

            spacing: ThemeService.spacing

            Section {
                icon: "gpu"
                title: gpuItem.gpu?.name || TranslationService.tr("performance.gpu")
                detail: Logic.celsius(gpuItem.gpu?.temperature)
                value: root.percent(gpuItem.gpu?.utilization)
                level: (gpuItem.gpu?.utilization ?? 0) / 100
            }

            Fact {
                label: TranslationService.tr("performance.vram")
                value: gpuItem.hasVram ? `${Logic.gib(gpuItem.gpu.memoryUsedMiB, "mib", TranslationService.locale)} / ${Logic.gib(gpuItem.gpu.memoryTotalMiB, "mib", TranslationService.locale)}` : ""
            }

            Fact {
                label: TranslationService.tr("performance.fan")
                value: root.percent(gpuItem.gpu?.fanPercent)
            }
        }
    }

    Column {
        spacing: ThemeService.spacingSm
        visible: root.disks.length > 0 || SystemMetricsService.fans.length > 0

        Repeater {
            model: root.disks.length

            delegate: Fact {
                required property int index

                label: root.disks[index]?.label ?? ""
                value: Logic.celsius(root.disks[index]?.celsius)
            }
        }

        Repeater {
            model: SystemMetricsService.fans.length

            delegate: Fact {
                required property int index
                readonly property var fan: SystemMetricsService.fans[index] ?? null

                label: fan?.label || TranslationService.tr("performance.fanNumber", { number: index + 1 })
                value: fan === null ? "" : `${fan.rpm} RPM`
            }
        }
    }
}
