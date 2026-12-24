.pragma library

// The rows of the font picker (settings field kind "font", P5-015): ""
// (the system's default) first, then the installed families that contain
// every word of `query` (case ignored), sorted, without repeats. A chosen
// family that is not installed stays listed, so it can be seen and changed.
// `families` may be an array or any list with a length (Qt.fontFamilies()
// gives a Qt string list, which is not an Array).
function rows(families, query, chosen) {
    const words = typeof query === "string" ? query.toLowerCase().split(/\s+/).filter(w => w !== "") : [];
    const all = families !== null && typeof families === "object" && typeof families.length === "number" ? Array.from(families).filter(f => typeof f === "string" && f.trim() !== "") : [];
    if (typeof chosen === "string" && chosen !== "" && !all.includes(chosen))
        all.push(chosen);
    const unique = Array.from(new Set(all)).sort((a, b) => a.localeCompare(b, undefined, { sensitivity: "base" }));
    const found = unique.filter(f => words.every(w => f.toLowerCase().includes(w)));
    return words.length === 0 ? [""].concat(found) : found;
}
