import QtQuick
import qs.services.config
import qs.services.system
import qs.services.theme

// The whole disk as a bar (P7-001): what is used, and of that what can be
// freed in `primary`. Empty until it is measured.
Rectangle {
    id: root

    readonly property var disk: CleanupService.disk
    readonly property real used: root.disk === null ? 0 : Math.min(1, root.disk.used / root.disk.size)
    readonly property real free: root.disk === null ? 0 : Math.min(root.used, CleanupService.total / root.disk.size)

    implicitHeight: Math.round(8 * ThemeService.uiScale)
    radius: height / 2
    color: ThemeService.surfaceHovered

    Accessible.role: Accessible.ProgressBar
    Accessible.name: root.disk === null ? "" : TranslationService.tr("cleanup.disk", {
        used: CleanupService.formatSize(root.disk.used), size: CleanupService.formatSize(root.disk.size) })

    Rectangle {
        visible: root.used > 0
        width: Math.max(height, root.width * root.used)
        height: parent.height
        radius: parent.radius
        color: ThemeService.textDisabled
    }

    Rectangle {
        visible: root.free > 0
        width: Math.max(height, root.width * root.free)
        height: parent.height
        radius: parent.radius
        color: ThemeService.primary
    }
}
