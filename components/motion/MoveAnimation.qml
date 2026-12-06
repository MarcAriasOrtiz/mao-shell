import QtQuick
import qs.services.theme

// Movement: position, size, scale or rotation (P5-001). Instant below the
// "full" motion level. `speed`: "fast", "normal" (default) or "slow".
//
//   Behavior on x { MoveAnimation {} }
NumberAnimation {
    property string speed: "normal"

    duration: speed === "fast" ? ThemeService.durationFast : speed === "slow" ? ThemeService.durationSlow : ThemeService.durationNormal
    easing.type: ThemeService.easing
}
