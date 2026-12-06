import QtQuick
import qs.services.theme

// An organic entrance that overshoots a little and settles (P5-001): pop-ins,
// panels opening, a widget rising. Instant below the "full" motion level.
//
//   Behavior on scale { ElasticAnimation {} }
NumberAnimation {
    property string speed: "normal"

    duration: speed === "fast" ? ThemeService.durationNormal : ThemeService.durationSlow
    easing.type: ThemeService.easingElastic
    easing.overshoot: ThemeService.elasticOvershoot
}
