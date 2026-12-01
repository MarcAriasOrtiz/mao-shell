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
