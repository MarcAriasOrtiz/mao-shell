pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.icons
import qs.components.inputs
import qs.components.text
import qs.services.applications
import qs.services.config
import qs.services.theme

// Chooses an ordered list of installed applications (P5-010, settings field
// kind "favorites"): the chosen ones, each with move up, move down and remove, then a search
// of the installed applications to add more, up to `max`. Ids that are no
// longer installed stay listed (dimmed) until removed. Only asks: the owner
// saves `requested(list)` and updates `value`.
Column {
    id: root

    // Desktop entry ids.
    property var value: []
    property int max: 12
    property string label: ""

    signal requested(var list)

    readonly property var matches: query.text.trim() === "" ? [] : ApplicationService.search(query.text).filter(a => !root.value.includes(a.id)).slice(0, 5)

    function entry(id: string): var {
        return ApplicationService.apps.find(a => a.id === id) ?? null;
    }

    spacing: ThemeService.spacingSm

    Repeater {
        model: root.value

        Row {
            id: chosen

            required property string modelData
            required property int index
            readonly property var app: root.entry(chosen.modelData)

            spacing: ThemeService.spacingSm

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 1.4)
                height: width
                source: ApplicationService.iconSource(chosen.app?.icon ?? "")
                sourceSize: Qt.size(width, height)
                asynchronous: true
            }

            TextLabel {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(ThemeService.textSize * 14)
                elide: Text.ElideRight
                tone: chosen.app ? "normal" : "disabled"
                text: chosen.app ? chosen.app.name : TranslationService.tr("settings.apps.missing", { id: chosen.modelData })
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-up"
                iconSize: "normal"
                enabled: chosen.index > 0
                label: `${TranslationService.tr("settings.widgets.up")}: ${chosen.app?.name ?? chosen.modelData}`
                onClicked: {
                    const list = root.value.slice();
                    list.splice(chosen.index - 1, 0, list.splice(chosen.index, 1)[0]);
                    root.requested(list);
                }
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "chevron-down"
                iconSize: "normal"
                enabled: chosen.index < root.value.length - 1
                label: `${TranslationService.tr("settings.widgets.down")}: ${chosen.app?.name ?? chosen.modelData}`
                onClicked: {
                    const list = root.value.slice();
                    list.splice(chosen.index + 1, 0, list.splice(chosen.index, 1)[0]);
                    root.requested(list);
                }
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "close"
                iconSize: "normal"
                label: `${TranslationService.tr("settings.apps.remove")}: ${chosen.app?.name ?? chosen.modelData}`
                onClicked: root.requested(root.value.filter(id => id !== chosen.modelData))
            }
        }
    }

    TextField {
        id: query

        visible: root.value.length < root.max
        width: Math.min(parent.width, 360)
        label: root.label
        placeholder: TranslationService.tr("settings.apps.search")
    }

    Flow {
        width: parent.width
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.matches

            ActionButton {
                required property var modelData

                text: `+ ${modelData.name}`
                onClicked: {
                    root.requested(root.value.concat([modelData.id]));
                    query.text = "";
                }
            }
        }
    }
}
