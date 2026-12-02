.pragma library

// Pure logic for SessionService.

// method/can: logind's Manager methods; "" for log out, which Hyprland does.
// confirm: whether the action asks first (COMPONENT_SPECS.md §18).
const ACTIONS = {
    suspend: { method: "Suspend", can: "CanSuspend", confirm: false, icon: "suspend" },
    logout: { method: "", can: "", confirm: true, icon: "logout" },
    reboot: { method: "Reboot", can: "CanReboot", confirm: true, icon: "reboot" },
    shutdown: { method: "PowerOff", can: "CanPowerOff", confirm: true, icon: "power" }
};
const NAMES = ["suspend", "logout", "reboot", "shutdown"];

function isAction(name) {
    return NAMES.includes(name);
}

function call(method, signature) {
    return ["busctl", "--system", "--timeout=60", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
        "org.freedesktop.login1.Manager", method].concat(signature);
}

// The argument arrays. "b true" lets polkit ask the user when it must.
function actionCommand(name) {
    return call(ACTIONS[name].method, ["b", "true"]);
}

function canCommand(name) {
    return call(ACTIONS[name].can, []);
}

// Whether a CanX reply ('s "yes"') offers the action. Anything but a known
// refusal does: logind also answers "challenge" and inhibitor variants.
function parseCan(stdout) {
    const m = /^s "([a-z-]+)"\s*$/.exec(String(stdout ?? ""));
    return m !== null && m[1] !== "no" && m[1] !== "na";
}

// Translation key for a failed run.
function errorKey(outcome, stderr) {
    const text = String(stderr ?? "");
    if (/inhibit/i.test(text))
        return "session.error.inhibited";
    if (/authenti|denied|not permitted|not authorized/i.test(text))
        return "session.error.denied";
    return outcome === "timeout" ? "session.error.timeout" : "session.error.failed";
}
