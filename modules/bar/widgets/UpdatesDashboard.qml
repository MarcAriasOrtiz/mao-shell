pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.layouts
import qs.components.text
import qs.services.config
import qs.services.theme
import qs.services.updates
import qs.services.focus
import "updatesWidgetLogic.js" as Logic

// Update details (COMPONENT_SPECS.md §17): state, sources, last check, age of the newest
// AUR update, and packages. Installing happens only in a terminal.
Column {
    id: root

    readonly property int contentWidth: Math.round(380 * ThemeService.uiScale)
    readonly property string updateState: Logic.state(UpdateService.status, UpdateService.checkFailed, UpdateService.count, UpdateService.lastCheck)
    readonly property var packages: Logic.merged(UpdateService.official, UpdateService.aur)
    property double now: Date.now()

    width: root.contentWidth
    spacing: ThemeService.spacing

    function agoText(minutes: real): string {
        const ago = Logic.ago(minutes);
        return TranslationService.tr(ago.key, { n: ago.n });
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.now = Date.now()
    }

    Connections {
        target: UpdateService

        function onLastCheckChanged() {
            root.now = Date.now();
        }
    }

    component Fact: Item {
        id: fact

        property string label: ""
        property string value: ""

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
            text: fact.value
        }
    }

    Row {
        spacing: ThemeService.spacing

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: Logic.icon(root.updateState)
            tone: Logic.tone(root.updateState)
            size: "lg"
        }

        TextLabel {
            width: Math.min(implicitWidth, root.contentWidth - ThemeService.textSizeXl - 2 * ThemeService.spacing)
            wrapMode: Text.Wrap
            size: "lg"
            text: TranslationService.tr(`updates.state.${root.updateState}`, { n: UpdateService.count })
        }
    }

    TextLabel {
        visible: root.updateState === "failed" && UpdateService.count > 0
        width: root.contentWidth
        wrapMode: Text.Wrap
        tone: "muted"
        text: TranslationService.tr("updates.kept", { n: UpdateService.count })
    }

    Column {
        spacing: ThemeService.spacingSm

        Fact {
            label: TranslationService.tr("updates.official")
            value: TranslationService.tr(Logic.sourceKey(UpdateService.official), { n: UpdateService.official.count })
        }

        Fact {
            label: "AUR"
            value: TranslationService.tr(Logic.sourceKey(UpdateService.aur), { n: UpdateService.aur.count })
        }

        Fact {
            readonly property var age: Logic.newestAge(UpdateService.aur, root.now)

            label: TranslationService.tr("updates.newest")
            value: age === null ? "" : root.agoText(age * 60)
        }

        Fact {
            label: TranslationService.tr("updates.lastCheck")
            value: UpdateService.lastCheck > 0 ? root.agoText((root.now - UpdateService.lastCheck) / 60000) : ""
        }
    }

    ScrollList {
        id: list

        readonly property int rowHeight: Math.round(ThemeService.textSize * 1.9)

        visible: root.packages.length > 0
        width: root.contentWidth
        implicitHeight: Math.min(8, root.packages.length) * list.rowHeight
        label: TranslationService.tr("updates.packages")
        showCurrent: list.activeFocus && FocusService.keyboard
        model: root.packages.length

        delegate: Item {
            id: row

            required property int index
            readonly property var pkg: root.packages[row.index] ?? null

            width: ListView.view?.width ?? 0
            height: list.rowHeight

            Accessible.role: Accessible.ListItem
            Accessible.name: row.pkg === null ? "" : `${row.pkg.name} ${row.pkg.to}`

            TextLabel {
                id: name

                anchors.left: parent.left
                anchors.leftMargin: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, parent.width * 0.5)
                text: row.pkg === null ? "" : row.pkg.name
            }

            TextLabel {
                id: aurMark

                anchors.left: name.right
                anchors.leftMargin: ThemeService.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                visible: row.pkg?.aur ?? false
                text: "AUR"
                size: "sm"
                tone: "muted"
            }

            TextLabel {
                anchors.left: aurMark.visible ? aurMark.right : name.right
                anchors.leftMargin: ThemeService.spacing
                anchors.right: parent.right
                anchors.rightMargin: ThemeService.spacing
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignRight
                text: row.pkg === null ? "" : `${row.pkg.from} → ${row.pkg.to}`
                size: "sm"
                tone: "muted"
                mono: true
            }
        }
    }

    Row {
        visible: UpdateService.openError !== ""
        spacing: ThemeService.spacingSm

        Icon {
            name: "error"
            tone: "error"
        }

        TextLabel {
            width: Math.min(implicitWidth, root.contentWidth - ThemeService.textSizeXl - ThemeService.spacing)
            wrapMode: Text.Wrap
            text: UpdateService.openError === "" ? "" : TranslationService.tr(UpdateService.openError)
        }
    }

    Row {
        spacing: ThemeService.spacing

        ActionButton {
            emphasized: UpdateService.count > 0
            text: TranslationService.tr("updates.open")
            onClicked: UpdateService.openTerminal()
        }

        ActionButton {
            visible: UpdateService.status !== "initializing"
            busy: UpdateService.checking
            text: TranslationService.tr("updates.check")
            onClicked: UpdateService.check()
        }
    }
}
