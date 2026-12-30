pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.motion
import qs.components.text
import qs.services.config
import qs.services.system
import qs.services.theme

// A category of the cleanup (P7-001): its box in the colour of its squares,
// its name and size, and with the arrow what it contains. A click, Space or
// Enter chooses it (`toggled`); not while its application is open.
Column {
    id: root

    required property var item
    property color swatch: ThemeService.primary
    property bool chosen: false
    property bool lit: false
    property bool expanded: false
    readonly property bool available: root.item.state === "ready"
    readonly property bool hovered: pointer.containsMouse || line.activeFocus
    readonly property var contents: CleanupService.contents[root.item.id] ?? null

    signal toggled()

    function activate() {
        if (root.available && root.enabled)
            root.toggled();
    }

    // Read when it opens, and again after a new measurement.
    function read() {
        if (root.expanded && root.contents === null)
            CleanupService.showContents(root.item.id);
    }

    onExpandedChanged: root.read()
    onContentsChanged: root.read()

    Item {
        id: line

        width: parent.width
        height: Math.round(ThemeService.textSize * 2)
        activeFocusOnTab: root.available

        Accessible.role: Accessible.CheckBox
        Accessible.name: [name.text, amount.text, detail.text, lock.visible ? TranslationService.tr("cleanup.password") : ""].filter(t => t !== "").join(", ")
        Accessible.checkable: true
        Accessible.checked: root.chosen
        Accessible.focusable: root.available
        Accessible.onToggleAction: root.activate()
        Accessible.onPressAction: root.activate()

        Keys.onPressed: event => {
            if (!event.isAutoRepeat && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
                event.accepted = true;
                root.activate();
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: ThemeService.radiusSm
            color: ThemeService.surfaceHovered
            opacity: root.lit ? 1 : 0

            Behavior on opacity {
                FadeAnimation {}
            }
        }

        FocusRing {
            shown: line.activeFocus
            radius: ThemeService.radiusSm + ThemeService.focusRingWidth * 2
        }

        MouseArea {
            id: pointer

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.activate()
        }

        Rectangle {
            id: box

            x: ThemeService.spacingSm
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(ThemeService.textSize * 1.25)
            height: width
            radius: Math.round(width / 4)
            color: root.chosen ? root.swatch : "transparent"
            border.width: 2
            border.color: root.swatch
            opacity: root.available ? 1 : ThemeService.disabledOpacity

            // The surface on a colour that stands out from it.
            Canvas {
                anchors.fill: parent
                visible: root.chosen
                property color ink: ThemeService.surface

                onInkChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.strokeStyle = ink;
                    c.lineWidth = width * 0.14;
                    c.lineCap = "round";
                    c.lineJoin = "round";
                    c.moveTo(width * 0.27, height * 0.52);
                    c.lineTo(width * 0.44, height * 0.69);
                    c.lineTo(width * 0.74, height * 0.34);
                    c.stroke();
                }
            }
        }

        TextLabel {
            id: name

            anchors.left: box.right
            anchors.leftMargin: ThemeService.spacing
            anchors.right: detail.visible ? detail.left : lock.visible ? lock.left : amount.left
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            tone: root.available ? "normal" : "disabled"
            text: CleanupService.nameOf(root.item.id)
        }

        TextLabel {
            id: detail

            visible: !root.available
            anchors.right: amount.left
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            size: "sm"
            tone: "muted"
            text: root.available ? "" : TranslationService.tr("cleanup.inUse")
        }

        Icon {
            id: lock

            visible: root.available && root.item.owner === "root"
            anchors.right: amount.left
            anchors.rightMargin: ThemeService.spacing
            anchors.verticalCenter: parent.verticalCenter
            width: ThemeService.textSize
            height: width
            name: "lock"
            tone: "muted"
        }

        TextLabel {
            id: amount

            anchors.right: arrow.left
            anchors.verticalCenter: parent.verticalCenter
            mono: true
            size: "sm"
            tone: "muted"
            text: CleanupService.formatSize(root.item.bytes)
        }

        IconButton {
            id: arrow

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            icon: root.expanded ? "chevron-up" : "chevron-down"
            iconSize: "sm"
            label: `${TranslationService.tr("cleanup.contents")}: ${name.text}`
            onClicked: root.expanded = !root.expanded
        }
    }

    // What it contains: what is seen first is the largest.
    ListView {
        id: list

        readonly property real rowHeight: Math.round(ThemeService.textSize * 1.4)

        visible: root.expanded
        x: name.x
        width: parent.width - x - arrow.width
        height: Math.min(6, count) * rowHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.expanded ? root.contents ?? [] : []

        delegate: Item {
            id: entry

            required property var modelData

            width: list.width
            height: list.rowHeight

            TextLabel {
                anchors.left: parent.left
                anchors.right: entrySize.left
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideMiddle
                size: "sm"
                tone: "muted"
                text: entry.modelData.name
            }

            TextLabel {
                id: entrySize

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                size: "sm"
                tone: "muted"
                mono: true
                text: CleanupService.formatSize(entry.modelData.bytes)
            }
        }
    }
}
