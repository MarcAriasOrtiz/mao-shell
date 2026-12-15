pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.text
import qs.services.audio
import qs.services.config
import qs.services.theme

// The audio device of one kind in the Control Center's sound block (P5-026):
// the current device's name; with more than one device, a click (or Enter,
// Return, Space) unfolds the list right below to choose another, and the
// choice folds it again. Only asks AudioService; the list follows what
// PipeWire reports.
//
// Properties: kind ("sink" or "source"), devices (AudioService.sinks or
// .sources), current (AudioService.sink or .source).
Column {
    id: root

    property string kind: "sink"
    property var devices: []
    property var current: null
    property bool expanded: false

    readonly property bool choosable: root.devices.length > 1

    spacing: ThemeService.spacingSm
    onChoosableChanged: if (!root.choosable) root.expanded = false

    Item {
        id: header

        readonly property bool hovered: root.choosable && pointer.containsMouse

        width: parent.width
        height: Math.max(label.implicitHeight, chevron.height)
        activeFocusOnTab: root.choosable

        Accessible.role: Accessible.ComboBox
        Accessible.name: TranslationService.tr(root.kind === "sink" ? "control.outputDevice" : "control.inputDevice")
        Accessible.description: label.text
        Accessible.onPressAction: header.activate()

        function activate() {
            if (root.choosable)
                root.expanded = !root.expanded;
        }

        Keys.onReturnPressed: header.activate()
        Keys.onEnterPressed: header.activate()
        Keys.onSpacePressed: header.activate()

        TextLabel {
            id: label

            anchors.left: parent.left
            anchors.right: chevron.left
            anchors.rightMargin: ThemeService.spacingSm
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            size: "sm"
            tone: header.hovered ? "normal" : "muted"
            text: root.current?.description ?? ""
        }

        Icon {
            id: chevron

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.choosable
            name: root.expanded ? "chevron-up" : "chevron-down"
            size: "sm"
            tone: "muted"
        }

        FocusRing {
            shown: header.activeFocus
            radius: ThemeService.radiusSm
        }

        MouseArea {
            id: pointer

            anchors.fill: parent
            hoverEnabled: true
            enabled: root.choosable
            cursorShape: Qt.PointingHandCursor
            onClicked: header.activate()
        }
    }

    Repeater {
        model: root.expanded ? root.devices.length : 0

        OptionRow {
            required property int index
            readonly property var device: root.devices[index] ?? null

            width: root.width
            text: device?.description ?? ""
            selected: device?.isDefault ?? false
            onClicked: {
                if (device !== null && !device.isDefault)
                    AudioService.setDefault(root.kind, device.name);
                root.expanded = false;
            }
        }
    }
}
