pragma ComponentBehavior: Bound

import QtQuick
import qs.components.icons
import qs.components.layouts
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.focus
import "bluetoothWidgetLogic.js" as Logic

// Bluetooth devices under their category. rows come from bluetoothWidgetLogic's
// rows(); chosen gives the address of the one clicked, or chosen with Enter.
ScrollList {
    id: root

    property var rows: []
    readonly property int rowHeight: Math.round(ThemeService.textSize * 3.4)
    readonly property int headerHeight: Math.round(ThemeService.textSize * 2)

    signal chosen(address: string)

    implicitHeight: {
        const total = root.rows.reduce((sum, r) => sum + root.rowHeight + (r.header === "" ? 0 : root.headerHeight), 0);
        return Math.max(root.rowHeight, Math.min(total, root.rowHeight * 6 + root.headerHeight * 3));
    }
    // By index, so a battery change does not rebuild the rows.
    model: root.rows.length
    showCurrent: root.activeFocus && FocusService.keyboard
    onActivated: index => root.chosen(root.rows[index]?.device.address ?? "")

    delegate: Item {
        id: row

        required property int index
        readonly property var device: root.rows[row.index]?.device ?? null
        readonly property string header: root.rows[row.index]?.header ?? ""
        readonly property string stateText: TranslationService.tr(Logic.deviceKey(row.device))

        width: ListView.view?.width ?? 0
        height: root.rowHeight + (row.header === "" ? 0 : root.headerHeight)

        Accessible.role: Accessible.ListItem
        Accessible.name: row.device === null ? "" : `${row.device.name}, ${TranslationService.tr(Logic.typeKey(row.device.type))}, ${row.stateText}`
        Accessible.onPressAction: root.chosen(row.device?.address ?? "")

        TextLabel {
            visible: row.header !== ""
            height: root.headerHeight
            verticalAlignment: Text.AlignVCenter
            x: ThemeService.spacing
            text: row.header === "" ? "" : TranslationService.tr(`bluetooth.category.${row.header}`)
            size: "sm"
            tone: "muted"
            font.bold: true
        }

        Item {
            anchors.bottom: parent.bottom
            width: parent.width
            height: root.rowHeight

            Rectangle {
                anchors.fill: parent
                radius: ThemeService.radiusSm
                color: ThemeService.surfaceHovered
                visible: pointer.containsMouse
            }

            Icon {
                id: rowIcon

                anchors.left: parent.left
                anchors.leftMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                name: Logic.deviceIcon(row.device?.type ?? "")
            }

            Column {
                anchors.left: rowIcon.right
                anchors.leftMargin: ThemeService.spacing
                anchors.right: battery.left
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter

                TextLabel {
                    width: parent.width
                    text: row.device?.name ?? ""
                    font.bold: row.device?.connected ?? false
                }

                TextLabel {
                    width: parent.width
                    // Unpaired is what all the discovered ones are: their type says more.
                    text: row.device?.state === "disconnected" && !row.device.paired ? TranslationService.tr(Logic.typeKey(row.device.type)) : row.stateText
                    size: "sm"
                    tone: "muted"
                }
            }

            TextLabel {
                id: battery

                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                text: typeof row.device?.battery === "number" ? `${row.device.battery} %` : ""
                size: "sm"
                tone: "muted"
                mono: true
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.chosen(row.device?.address ?? "")
            }
        }
    }
}
