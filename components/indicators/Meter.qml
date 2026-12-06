import QtQuick
import qs.services.theme

// Read-only level bar.
//
// Properties:
//   value:    0..1 (clamped).
//   vertical: false (default); true fills from the bottom.
//   label:    accessible name; "" for a decorative meter next to its value.
//   animated: true (default). false for groups of many meters.
// From `highAt` (default 0.9) the fill uses `warning`; the value next to the
// meter says the same without colour.
Rectangle {
    id: root

    property real value: 0
    property bool vertical: false
    property string label: ""
    property real highAt: 0.9
    property bool animated: true

    readonly property real level: Number.isFinite(root.value) ? Math.max(0, Math.min(1, root.value)) : 0

    implicitWidth: root.vertical ? 8 : 160
    implicitHeight: root.vertical ? 48 : 8
    radius: Math.min(width, height) / 2
    color: ThemeService.surfaceHovered

    Accessible.role: Accessible.ProgressBar
    Accessible.name: root.label
    Accessible.ignored: root.label === ""

    Rectangle {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: root.vertical ? parent.width : parent.width * root.level
        height: root.vertical ? parent.height * root.level : parent.height
        visible: root.level > 0
        radius: Math.min(parent.radius, width / 2, height / 2)
        color: root.level >= root.highAt ? ThemeService.warning : ThemeService.primary

        Behavior on width {
            enabled: root.animated

            NumberAnimation {
                duration: ThemeService.durationNormal
                easing.type: ThemeService.easing
            }
        }

        Behavior on height {
            enabled: root.animated

            NumberAnimation {
                duration: ThemeService.durationNormal
                easing.type: ThemeService.easing
            }
        }
    }
}
