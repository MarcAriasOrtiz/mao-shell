pragma ComponentBehavior: Bound

import QtQuick
import qs.components.buttons
import qs.components.controls
import qs.components.text
import qs.services.config
import qs.services.panels
import qs.services.screenshot
import qs.services.theme

// Panel of the screenshot widget (P5-008, user request 2026-12-07): capture
// a region or the whole screen after the chosen wait, copy to the clipboard
// (setting screenshot.copy) and open the folder. The panel closes before
// the capture, so it is not in it.
Column {
    id: root

    // Seconds to wait; starts at the widget's `delay` setting.
    property int delay: 0
    readonly property var delays: [0, 3, 5, 10]
    property string error: ""

    function capture(mode: string) {
        PanelService.close("");
        root.error = ScreenshotService.take(mode, Math.max(400, root.delay * 1000));
    }

    width: Math.round(ThemeService.textSize * 17)
    spacing: ThemeService.spacing

    TextLabel {
        size: "lg"
        text: TranslationService.tr("dashboard.action.screenshot")
    }

    Row {
        spacing: ThemeService.spacingSm

        ActionButton {
            emphasized: true
            text: TranslationService.tr("utility.screenshotRegion")
            onClicked: root.capture("region")
        }

        ActionButton {
            text: TranslationService.tr("utility.screenshotFull")
            onClicked: root.capture("full")
        }
    }

    TextLabel {
        tone: "muted"
        text: TranslationService.tr("utility.screenshotDelay")
    }

    Row {
        spacing: ThemeService.spacingSm

        Repeater {
            model: root.delays

            ActionButton {
                required property int modelData

                emphasized: root.delay === modelData
                text: modelData === 0 ? TranslationService.tr("utility.screenshotNow") : TranslationService.tr("utility.seconds", { n: modelData })
                onClicked: root.delay = modelData
            }
        }
    }

    Toggle {
        text: TranslationService.tr("utility.screenshotCopy")
        checked: ScreenshotService.copy
        onRequested: value => SettingsService.apply("screenshot.copy", value)
    }

    ActionButton {
        text: TranslationService.tr("dashboard.action.screenshotFolder")
        onClicked: {
            PanelService.close("");
            root.error = ScreenshotService.openFolder();
        }
    }

    TextLabel {
        visible: root.error !== "" && root.error !== "screenshot.error.busy"
        width: parent.width
        wrapMode: Text.Wrap
        tone: "muted"
        text: root.error === "" ? "" : TranslationService.tr(root.error)
    }
}
