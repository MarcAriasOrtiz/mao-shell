pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.config
import qs.services.network
import qs.services.theme
import "networkWidgetLogic.js" as Logic

// Network dashboard (COMPONENT_SPECS.md §14.2): connection, addresses, traffic, VPN
// state and, with Wi-Fi hardware, its networks. Traffic is read while it exists.
Column {
    id: root

    readonly property int contentWidth: Math.round(360 * ThemeService.uiScale)
    readonly property var primary: NetworkService.primary
    readonly property var traffic: NetworkService.traffic[root.primary?.device ?? ""] ?? null

    width: root.contentWidth
    spacing: ThemeService.spacingLg

    NetworkConsumer {
        traffic: true
    }

    component Fact: Item {
        id: fact

        property string label: ""
        property string value: ""
        property bool mono: false

        visible: fact.value !== ""
        width: root.contentWidth
        height: factLabel.height

        TextLabel {
            id: factLabel

            text: fact.label
            tone: "muted"
        }

        TextLabel {
            anchors.left: factLabel.right
            anchors.leftMargin: ThemeService.spacing
            anchors.right: parent.right
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideMiddle
            mono: fact.mono
            text: fact.value
        }
    }

    Column {
        spacing: ThemeService.spacingSm

        TextLabel {
            width: root.contentWidth
            text: TranslationService.tr(Logic.stateKey(NetworkService.status, root.primary, NetworkService.connectivity))
            size: "lg"
            wrapMode: Text.Wrap
        }

        Fact {
            label: TranslationService.tr("network.type")
            value: root.primary === null ? "" : TranslationService.tr(root.primary.type === "wifi" ? "network.wifi" : "network.ethernet")
        }

        ConnectionName {
            visible: root.primary !== null
            width: root.contentWidth
            label: TranslationService.tr("network.name")
            aliasId: NetworkService.primaryId
            original: root.primary?.name ?? ""
        }

        Fact {
            label: TranslationService.tr("network.ipv4")
            value: root.primary?.ipv4 ?? ""
            mono: true
        }

        Fact {
            label: TranslationService.tr("network.ipv6")
            value: root.primary?.ipv6 ?? ""
            mono: true
        }

        Fact {
            label: TranslationService.tr("network.speed")
            value: Logic.linkSpeed(root.primary?.linkSpeed ?? 0)
        }

        Fact {
            label: TranslationService.tr("network.signal")
            value: typeof root.primary?.signal === "number" ? `${root.primary.signal} %` : ""
        }

        // Always shown with a connection, so the panel does not grow after the first read.
        Fact {
            label: TranslationService.tr("network.download")
            value: root.primary === null ? "" : Logic.rate(root.traffic?.rx, TranslationService.locale) || "–"
            mono: true
        }

        Fact {
            label: TranslationService.tr("network.upload")
            value: root.primary === null ? "" : Logic.rate(root.traffic?.tx, TranslationService.locale) || "–"
            mono: true
        }
    }

    Column {
        visible: NetworkService.vpns.length > 0
        spacing: ThemeService.spacingSm

        TextLabel {
            text: TranslationService.tr("network.vpn")
            font.bold: true
        }

        Repeater {
            model: NetworkService.vpns.length

            delegate: ConnectionName {
                required property int index
                readonly property var vpn: NetworkService.vpns[index] ?? null

                width: root.contentWidth
                nameFirst: true
                aliasId: vpn === null ? "" : `vpn:${vpn.name}`
                original: vpn?.name ?? ""
                label: vpn === null ? "" : [TranslationService.tr(vpn.connected ? "network.vpn.on" : "network.vpn.off"), vpn.ipv4 ?? ""].filter(t => t !== "").join(" · ")
            }
        }
    }

    Loader {
        active: NetworkService.wifi !== null
        visible: active
        sourceComponent: WifiView {
            width: root.contentWidth
        }
    }
}
