.pragma library

// Clock widget logic: format validation and presentation helpers. Pure, so it
// can be unit tested.
//
// The format is a Qt date/time format (Qt.formatDateTime). Only date and time
// letters (d M y H h m s z A a P p) and the separators " : . , - /" are
// accepted, at most 32 characters, with at least one hour or minute letter.

const DEFAULT_FORMAT = "HH:mm";
const MAX_LENGTH = 32;
const ALLOWED = /^[dMyHhmszAaPp :.,\-/]+$/;

// Returns { format, error }: the format to use and, when the given one was
// rejected, the reason (the default is used then).
function validateFormat(format) {
    if (typeof format !== "string" || format.length === 0)
        return { format: DEFAULT_FORMAT, error: "format must be a non-empty string" };
    if (format.length > MAX_LENGTH)
        return { format: DEFAULT_FORMAT, error: `format longer than ${MAX_LENGTH} characters` };
    if (!ALLOWED.test(format))
        return { format: DEFAULT_FORMAT, error: `format "${format}" contains unsupported characters` };
    if (!/[Hhm]/.test(format))
        return { format: DEFAULT_FORMAT, error: `format "${format}" shows neither hours nor minutes` };
    return { format: format, error: "" };
}

// True when the format shows seconds, so the clock must tick every second
// instead of every minute.
function showsSeconds(format) {
    return /s/.test(format);
}

// Text for a vertical bar: each group of the formatted time on its own line
// ("13:45" -> "13\n45").
function verticalText(text) {
    return String(text).split(/[\s:.,\-/]+/).filter(part => part !== "").join("\n");
}

// The weeks shown for a month: six rows of seven days starting on
// firstDay (Qt's Locale.firstDayOfWeek: 0 Sunday ... 6 Saturday, 7 also Sunday),
// so the grid never changes height. Each day is { year, month (0-11), day,
// inMonth, today }; today is { year, month, day }.
function monthGrid(year, month, firstDay, today) {
    const start = new Date(year, month, 1);
    const offset = (start.getDay() - (firstDay % 7) + 7) % 7;
    const weeks = [];
    for (let w = 0; w < 6; w++) {
        const week = [];
        for (let i = 0; i < 7; i++) {
            const date = new Date(year, month, 1 - offset + w * 7 + i);
            week.push({
                year: date.getFullYear(),
                month: date.getMonth(),
                day: date.getDate(),
                inMonth: date.getMonth() === month,
                today: !!today && date.getFullYear() === today.year && date.getMonth() === today.month && date.getDate() === today.day
            });
        }
        weeks.push(week);
    }
    return weeks;
}

// The month `delta` months after { year, month }.
function addMonths(year, month, delta) {
    const total = year * 12 + month + delta;
    return { year: Math.floor(total / 12), month: ((total % 12) + 12) % 12 };
}

// The seven weekday indexes (0 Sunday ... 6 Saturday) in display order.
function weekdays(firstDay) {
    return [0, 1, 2, 3, 4, 5, 6].map(i => (i + firstDay) % 7);
}

// "YYYY-MM-DD" -> a local Date, or null.
function parseDate(text) {
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(text ?? ""));
    return m ? new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])) : null;
}

// Minutes or hours since `then`, for "data from ... ago": { value, unit }
// with unit "min" or "h".
function age(then, now) {
    const minutes = Math.max(0, Math.round((now - then) / 60000));
    return minutes < 120 ? { value: minutes, unit: "min" } : { value: Math.round(minutes / 60), unit: "h" };
}
