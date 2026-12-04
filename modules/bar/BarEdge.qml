pragma ComponentBehavior: Bound

import QtQuick
import qs.services.theme
import "../../core/widgetRegistry.js" as Widgets

// The area of one bar, with three sections laid out along the bar: start
// (left or top), center and end (right or bottom). Horizontal on the top and
// bottom bars, vertical on the left and right bars. Each section shows its
// widgets in order, each one in its own WidgetHost.
Item {
    id: root

    // "top", "bottom", "left" or "right".
    required property string edge
    required property var screenScope
    // Enabled widgets of this bar, from widgetRegistry.normalize.
    property var widgets: []

    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property alias startSection: start
    readonly property alias centerSection: center
    readonly property alias endSection: end

    // The WidgetHost of the widget with this id, or null.
    function findHost(id: string): var {
        for (const section of [start, center, end]) {
            for (const child of section.children) {
                if (child instanceof WidgetHost && child.widget.id === id)
                    return child;
            }
        }
        return null;
    }

    // A section's widget list as a string, so a configuration change that does
    // not touch this section does not rebuild (and reload) its widgets.
    function sectionKey(section: string): string {
        return JSON.stringify(Widgets.sectionWidgets(root.widgets, section));
    }

    readonly property real length: root.vertical ? root.height : root.width

    function lengthOf(item: Item): real {
        return root.vertical ? item.height : item.width;
    }

    // Length a widget may use: its section's room minus the other visible
    // widgets and the spacing between them. Only widgets that declare `room`
    // use it (WidgetHost); one such widget per section avoids a binding loop.
    function roomFor(section: Section, host: Item): real {
        let others = 0;
        for (const child of section.children) {
            if (child !== host && child instanceof WidgetHost && child.visible)
                others += root.lengthOf(child) + section.spacing;
        }
        return Math.max(0, section.room - others);
    }

    component Section: Grid {
        id: section

        required property string name
        readonly property string key: root.sectionKey(section.name)
        // Free length for this section: the center section may use what the
        // longer of start and end leaves on both sides; start and end share
        // what the center leaves.
        readonly property real room: section.name === "center"
            ? root.length - 2 * (Math.max(root.lengthOf(start), root.lengthOf(end)) + ThemeService.spacingMd + ThemeService.spacingLg)
            : (root.length - root.lengthOf(center)) / 2 - ThemeService.spacingMd - ThemeService.spacingLg

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: ThemeService.spacing
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Repeater {
            model: JSON.parse(section.key)

            delegate: WidgetHost {
                id: host

                required property var modelData

                widget: modelData
                room: root.roomFor(section, host)
                edge: root.edge
                vertical: root.vertical
                screenScope: root.screenScope
            }
        }
    }

    Section {
        id: start

        name: "start"
        anchors {
            left: root.vertical ? undefined : parent.left
            leftMargin: ThemeService.spacingMd
            top: root.vertical ? parent.top : undefined
            topMargin: ThemeService.spacingMd
            verticalCenter: root.vertical ? undefined : parent.verticalCenter
            horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        }
    }

    Section {
        id: center

        name: "center"
        anchors.centerIn: parent
    }

    Section {
        id: end

        name: "end"
        anchors {
            right: root.vertical ? undefined : parent.right
            rightMargin: ThemeService.spacingMd
            bottom: root.vertical ? parent.bottom : undefined
            bottomMargin: ThemeService.spacingMd
            verticalCenter: root.vertical ? undefined : parent.verticalCenter
            horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        }
    }
}
