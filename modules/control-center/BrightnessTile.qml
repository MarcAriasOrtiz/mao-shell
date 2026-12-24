pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.icons
import qs.components.text
import "../dashboard"
import qs.services.config
import qs.services.system
import qs.services.theme

// Dashboard tile (P5-026, COMPONENT_SPECS §21.6): a brightness slider per
// backlight the kernel exposes. Shown only when there is one (GeneralView).
// The brightness is followed only while the tile is shown.
DashboardBlock {
    id: root

    clickable: false
    icon: "brightness"
    title: TranslationService.tr("control.display")
    centerContent: true

    QtObject {
        id: consumer

        property string key: ""
        readonly property bool active: root.visible

        function update() {
            if (consumer.key === "")
                return;
            if (consumer.active)
                BrightnessService.acquire(consumer.key);
            else
                BrightnessService.release(consumer.key);
        }

        onActiveChanged: consumer.update()
        Component.onCompleted: {
            consumer.key = BrightnessService.newKey();
            consumer.update();
        }
        Component.onDestruction: BrightnessService.release(consumer.key)
    }

    Column {
        width: root.areaWidth
        spacing: ThemeService.spacingSm

        Repeater {
            model: BrightnessService.devices.length

            Row {
                id: line

                required property int index
                readonly property var device: BrightnessService.devices[line.index] ?? null

                width: parent.width
                spacing: ThemeService.spacingSm

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "brightness"
                    size: "sm"
                    tone: "muted"
                }

                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - percent.width - ThemeService.spacingSm
                    label: TranslationService.tr("control.brightness")
                    value: line.device?.fraction ?? 0
                    onRequested: value => BrightnessService.set(line.device?.name ?? "", value)
                }

                TextLabel {
                    id: percent

                    anchors.verticalCenter: parent.verticalCenter
                    mono: true
                    size: "sm"
                    text: `${Math.round((line.device?.fraction ?? 0) * 100)} %`
                }
            }
        }
    }
}
