pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.components.controls
import qs.components.icons
import qs.components.indicators
import qs.components.text
import "../bar/widgets"
import qs.services.audio
import qs.services.bluetooth
import qs.services.config
import qs.services.hyprland
import qs.services.network
import qs.services.notifications
import qs.services.files
import qs.services.panels
import qs.services.screenshot
import qs.services.system
import qs.services.theme
import qs.services.weather
import "dashboardLogic.js" as Logic
import "../bar/widgets/networkWidgetLogic.js" as NetworkText
import "../bar/widgets/performanceLogic.js" as Performance

// The General Dashboard's main view (COMPONENT_SPECS.md §21.4): clock, date,
// weather, calendar, performance, network, connected devices, workspaces and
// the active window of the panel's monitor, and the quick actions that exist.
// Everything comes from the existing services; nothing here asks for data
// except the metrics while the view is shown. A click on a block opens its
// detail as a subpanel.
Flickable {
    id: root

    readonly property string screen: PanelService.activeScreen
    readonly property var forecast: WeatherService.weather
    readonly property var performance: Performance.indicators({ cpu: true, memory: true, gpu: true },
        SystemMetricsService.cpuUsage, SystemMetricsService.memory, SystemMetricsService.gpus)
    readonly property var devices: Logic.connectedDevices(BluetoothService.devices, 3)
    readonly property var actions: Logic.quickActions({ screenshot: ScreenshotService.available, screenshotFolder: ScreenshotService.available, doNotDisturb: NotificationService.available, editBars: true, settings: true })
    readonly property real half: (root.width - ThemeService.spacingLg) / 2

    contentWidth: root.width
    contentHeight: column.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    MetricsConsumer {
        active: root.visible
    }

    Column {
        id: column

        width: root.width
        spacing: ThemeService.spacingLg

        // Two columns, asymmetric: time, calendar and actions on the left;
        // weather and the system at a glance on the right.
        Item {
            width: parent.width
            height: Math.max(leftColumn.height, system.height)

            SystemClock {
                id: clock

                precision: SystemClock.Minutes
            }

            Column {
                id: leftColumn

                anchors.left: parent.left
                width: root.width - root.half - ThemeService.spacingLg
                spacing: ThemeService.spacingLg

                Column {
                    id: clockColumn

                    TextLabel {
                        font.pixelSize: Math.round(ThemeService.textSizeXl * 2.4)
                        font.bold: true
                        mono: true
                        text: clock.date.toLocaleString(TranslationService.locale, "HH:mm")
                    }

                    TextLabel {
                        size: "lg"
                        text: {
                            const t = clock.date.toLocaleString(TranslationService.locale, "dddd");
                            return t.charAt(0).toLocaleUpperCase() + t.slice(1);
                        }
                    }

                    TextLabel {
                        tone: "muted"
                        text: clock.date.toLocaleString(TranslationService.locale, TranslationService.dateFormat)
                    }
                }

                CalendarView {}

                // Quick actions that exist.
                Flow {
                    width: parent.width
                    visible: root.actions.length > 0
                    spacing: ThemeService.spacingMd

                    Repeater {
                        model: root.actions

                        QuickAction {
                            id: action

                            required property var modelData

                            name: action.modelData.name
                            icon: action.modelData.icon
                        }
                    }
                }

                // Recent files and the trash at a glance (§25); details in
                // the "files" subpanel. Read when the dashboard opens.
                DashboardBlock {
                    width: parent.width
                    height: implicitHeight
                    icon: "folder"
                    title: TranslationService.tr("files.title")
                    onClicked: PanelService.openSubpanel("files")
                    Component.onCompleted: {
                        RecentFileService.refresh();
                        TrashService.refresh();
                    }

                    Column {
                        width: parent.width
                        spacing: ThemeService.spacingSm

                        Repeater {
                            model: RecentFileService.files.slice(0, 3)

                            TextLabel {
                                required property var modelData

                                width: parent.width
                                elide: Text.ElideMiddle
                                text: modelData.name
                            }
                        }

                        TextLabel {
                            width: parent.width
                            size: "sm"
                            tone: "muted"
                            text: TranslationService.tr("files.trash", { n: TrashService.count })
                        }
                    }
                }
            }

            Column {
                id: system

                anchors.right: parent.right
                width: root.half
                spacing: ThemeService.spacingMd

                DashboardBlock {
                    id: weatherBlock

                    width: parent.width
                    height: implicitHeight
                    icon: "weather-partly"
                    title: TranslationService.tr("weather.title")
                    onClicked: PanelService.openSubpanel("weather")

                    Row {
                        visible: root.forecast !== null
                        spacing: ThemeService.spacingMd

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: root.forecast?.current.icon ?? "unknown"
                            size: "xl"
                        }

                        TextLabel {
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Math.round(ThemeService.textSizeXl * 1.4)
                            mono: true
                            text: `${root.forecast?.current.temperature ?? ""}${WeatherService.units}`
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter

                            TextLabel {
                                text: TranslationService.tr(`weather.condition.${root.forecast?.current.condition ?? "unknown"}`)
                            }

                            TextLabel {
                                visible: root.forecast?.today != null
                                size: "sm"
                                tone: "muted"
                                text: TranslationService.tr("weather.maxMin", { max: `${root.forecast?.today?.max}°`, min: `${root.forecast?.today?.min}°` })
                            }

                            TextLabel {
                                size: "sm"
                                tone: "muted"
                                text: WeatherService.location?.name ?? ""
                                visible: text !== ""
                            }
                        }
                    }

                    TextLabel {
                        visible: root.forecast === null
                        width: parent.width
                        wrapMode: Text.Wrap
                        tone: "muted"
                        text: TranslationService.tr(WeatherService.status === "loading" || WeatherService.status === "ready" ? "weather.loading"
                            : `weather.${["noLocation", "unavailable", "disabled", "offline"].includes(WeatherService.status) ? WeatherService.status : "error"}`)
                    }
                }

                DashboardBlock {
                    width: parent.width
                    height: implicitHeight
                    icon: "cpu"
                    title: TranslationService.tr("dashboard.performance")
                    onClicked: PanelService.openSubpanel("performance")

                    Column {
                        width: parent.width
                        spacing: ThemeService.spacingSm

                        Repeater {
                            model: root.performance

                            Row {
                                id: metric

                                required property var modelData

                                width: parent.width
                                spacing: ThemeService.spacingSm

                                TextLabel {
                                    width: Math.round(ThemeService.textSize * 5)
                                    size: "sm"
                                    text: TranslationService.tr(`performance.${metric.modelData.name}`)
                                }

                                Meter {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - Math.round(ThemeService.textSize * 5) - Math.round(ThemeService.textSize * 3) - 2 * ThemeService.spacingSm
                                    value: metric.modelData.percent / 100
                                }

                                TextLabel {
                                    width: Math.round(ThemeService.textSize * 3)
                                    horizontalAlignment: Text.AlignRight
                                    size: "sm"
                                    mono: true
                                    text: `${metric.modelData.percent} %`
                                }
                            }
                        }
                    }
                }

                DashboardBlock {
                    width: parent.width
                    height: implicitHeight
                    icon: NetworkText.icon(NetworkService.primary, NetworkService.wifi)
                    title: TranslationService.tr("network.title")
                    onClicked: PanelService.openSubpanel("network")

                    Column {
                        width: parent.width

                        TextLabel {
                            width: parent.width
                            elide: Text.ElideRight
                            text: NetworkService.primary === null ? TranslationService.tr(NetworkText.stateKey(NetworkService.status, null, NetworkService.connectivity))
                                : NetworkService.displayName(NetworkService.primaryId, NetworkService.primary.name)
                        }

                        TextLabel {
                            width: parent.width
                            elide: Text.ElideRight
                            size: "sm"
                            tone: "muted"
                            visible: NetworkService.primary !== null
                            text: [TranslationService.tr(NetworkText.stateKey(NetworkService.status, NetworkService.primary, NetworkService.connectivity)),
                                Logic.address(NetworkService.primary),
                                NetworkService.vpns.length > 0 ? "VPN" : ""].filter(t => t !== "").join(" · ")
                        }
                    }
                }

                DashboardBlock {
                    width: parent.width
                    height: implicitHeight
                    icon: "bluetooth"
                    title: TranslationService.tr("dashboard.devices")
                    onClicked: PanelService.openSubpanel("bluetooth")

                    Column {
                        width: parent.width

                        // The audio output in use.
                        TextLabel {
                            width: parent.width
                            elide: Text.ElideRight
                            visible: AudioService.sink !== null
                            text: AudioService.sink?.description ?? ""
                        }

                        Repeater {
                            model: root.devices.shown

                            TextLabel {
                                id: device

                                required property var modelData

                                width: parent.width
                                elide: Text.ElideRight
                                size: "sm"
                                text: typeof device.modelData.battery === "number" ? `${device.modelData.name} · ${device.modelData.battery} %` : device.modelData.name
                            }
                        }

                        TextLabel {
                            width: parent.width
                            size: "sm"
                            tone: "muted"
                            visible: root.devices.more > 0 || root.devices.shown.length === 0
                            text: root.devices.more > 0 ? TranslationService.tr("dashboard.moreDevices", { n: root.devices.more })
                                : TranslationService.tr(BluetoothService.available ? "dashboard.noDevices" : "bluetooth.unavailable")
                        }
                    }
                }
            }
        }

        // Workspaces and the active window of this monitor.
        DashboardBlock {
            width: parent.width
            height: implicitHeight
            clickable: false
            icon: "dashboard"
            title: TranslationService.tr("workspaces.label")
            visible: HyprlandService.available

            Column {
                width: parent.width
                spacing: ThemeService.spacingSm

                Workspaces {
                    screenScope: ({ name: root.screen })
                }

                TextLabel {
                    width: parent.width
                    elide: Text.ElideMiddle
                    visible: text !== ""
                    text: HyprlandService.windowTitle(root.screen)
                }
            }
        }
    }
}
