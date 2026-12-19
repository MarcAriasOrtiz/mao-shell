pragma ComponentBehavior: Bound

import QtQuick
import qs.components.text
import qs.services.activity
import qs.services.config
import qs.services.panels
import "dashboardLogic.js" as Logic

// Dashboard tile (P5-018): the activity profiles, "None" first, as chips;
// a click switches through ActivityService, as in Settings → Activities.
// 2×1: two rows of two; 4×1: one row of four; 2×2: four rows of two. When
// there are more profiles than fit, the active one is kept in view. With no
// profile yet, a click opens Settings → Activities.
DashboardBlock {
    id: root

    readonly property bool empty: ActivityService.profiles.length === 0
    readonly property int maxChoices: root.cells.width >= 4 ? 4 : root.cells.height >= 2 ? 8 : 4
    readonly property var choices: Logic.activityChoices(ActivityService.profiles.map(p => p.name), ActivityService.active, root.maxChoices)

    clickable: root.empty
    icon: "gamepad"
    title: TranslationService.tr("dashboard.tile.activity")
    onClicked: {
        SettingsService.openSection("activity", "");
        PanelService.close("dashboard");
    }

    TextLabel {
        width: parent.width
        visible: root.empty
        text: TranslationService.tr("dashboard.activity.empty")
        tone: "muted"
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    TileChoice {
        width: parent.width
        height: root.areaHeight
        visible: !root.empty
        columns: root.cells.width >= 4 ? Math.max(1, root.choices.length) : 2
        label: root.title
        selected: ActivityService.active
        options: root.choices.map(name => ({
            value: name,
            text: name === "" ? TranslationService.tr("settings.activity.none") : name
        }))
        onChosen: value => {
            const error = ActivityService.switchTo(value);
            if (error !== "")
                console.warn(`activity tile: ${error}`);
        }
    }
}
