import QtQuick
import qs.services.theme
import "textLogic.js" as Logic

// Themed text element: font, size and colour come from ThemeService tokens.
//
// Properties (in addition to Text's own):
//   size: "sm" | "normal" (default) | "lg" | "xl" | "display"
//         -> textSizeSm/textSize/textSizeLg/textSizeXl/textSizeDisplay
//   tone: "normal" (default) | "muted" | "disabled" -> text/textMuted/textDisabled
//   mono: false (default). true uses fontMono with tabular numerals, for values
//         that must stay aligned while they change (clocks, percentages).
//   heading: false (default). true uses fontHeading at headingWeight, for
//         titles (Settings sections, the dashboard greeting, panel titles).
//
// An unknown size or tone falls back to "normal" and logs a warning.
// Text is rendered as plain text by default, so external strings are never
// interpreted as rich text. Long text elides on the right when a width is set.
// Colour changes follow the theme's own transition; no animation is added here.
Text {
    id: root

    property string size: Logic.DEFAULT_SIZE
    property string tone: Logic.DEFAULT_TONE
    property bool mono: false
    property bool heading: false

    readonly property string sizeToken: Logic.sizeToken(root.size) || Logic.sizeToken(Logic.DEFAULT_SIZE)
    readonly property string toneToken: Logic.toneToken(root.tone) || Logic.toneToken(Logic.DEFAULT_TONE)

    color: ThemeService[root.toneToken]
    font.family: root.mono ? ThemeService.fontMono : root.heading ? ThemeService.fontHeading : ThemeService.font
    font.pixelSize: ThemeService[root.sizeToken]
    font.features: root.mono ? { "tnum": 1 } : ({})
    textFormat: Text.PlainText
    elide: Text.ElideRight

    // Only headings set the weight, so `font.bold` keeps working elsewhere.
    Binding {
        target: root
        property: "font.weight"
        value: ThemeService.headingWeight
        when: root.heading
    }

    LoggingCategory {
        id: log
        name: "mao.components.text"
        defaultLogLevel: LoggingCategory.Info
    }

    function validate() {
        if (Logic.sizeToken(root.size) === "")
            console.warn(log, `TextLabel: unknown size "${root.size}", using "${Logic.DEFAULT_SIZE}"`);
        if (Logic.toneToken(root.tone) === "")
            console.warn(log, `TextLabel: unknown tone "${root.tone}", using "${Logic.DEFAULT_TONE}"`);
    }

    onSizeChanged: validate()
    onToneChanged: validate()
    Component.onCompleted: validate()
}
