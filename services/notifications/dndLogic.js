.pragma library

// Do Not Disturb (COMPONENT_SPECS.md §31.2). Pure. settings is the configuration
// group notifications.dnd; times are ms since the epoch, in local time.

const TIME = /^([01]\d|2[0-3]):([0-5]\d)$/;

// "HH:mm" in minutes since midnight, or null.
function minutes(text) {
    const m = TIME.exec(String(text ?? ""));
    return m ? Number(m[1]) * 60 + Number(m[2]) : null;
}

// The end of the scheduled period that contains `now`, or 0 when outside (or
// not scheduled). from == to is no period.
function scheduleEnd(settings, now) {
    const from = minutes(settings?.from);
    const to = minutes(settings?.to);
    if (!settings?.scheduled || from === null || to === null || from === to)
        return 0;
    const date = new Date(now);
    const current = date.getHours() * 60 + date.getMinutes();
    const inside = from < to ? current >= from && current < to : current >= from || current < to;
    if (!inside)
        return 0;
    const end = new Date(date.getFullYear(), date.getMonth(), date.getDate(), Math.floor(to / 60), to % 60);
    if (end.getTime() <= now)
        end.setDate(end.getDate() + 1);
    return end.getTime();
}

// "" when off, else why it is on: "manual", "temporary" or "schedule".
function reason(settings, now) {
    if (settings?.enabled === true)
        return "manual";
    if (typeof settings?.until === "number" && settings.until > now)
        return "temporary";
    if (scheduleEnd(settings, now) > 0 && !(settings.skipUntil > now))
        return "schedule";
    return "";
}

// When it ends by itself, or 0.
function endsAt(settings, now) {
    const why = reason(settings, now);
    return why === "temporary" ? settings.until : why === "schedule" ? scheduleEnd(settings, now) : 0;
}

// 8:00 of the next morning.
function tomorrow(now) {
    const d = new Date(now);
    return new Date(d.getFullYear(), d.getMonth(), d.getDate() + (d.getHours() < 8 ? 0 : 1), 8).getTime();
}

// Whether a notification shows no card.
function silences(settings, active, urgency, appName) {
    if (!active || (settings?.allowCritical !== false && urgency === "critical"))
        return false;
    return !(Array.isArray(settings?.exceptions) && settings.exceptions.includes(appName));
}

// The exceptions with the application added or removed.
function toggled(exceptions, appName) {
    const list = Array.isArray(exceptions) ? exceptions.filter(e => typeof e === "string") : [];
    return list.includes(appName) ? list.filter(e => e !== appName) : list.concat([appName]).slice(-100);
}
