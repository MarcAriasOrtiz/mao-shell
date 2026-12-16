.pragma library

// The rows of the font picker (settings field kind "font", P5-015): ""
// (the system's default) first, then the installed families that contain
// every word of `query` (case ignored), sorted, without repeats. A chosen
// family that is not installed stays listed, so it can be seen and changed.
function rows(families, query, chosen) {
    const words = typeof query === "string" ? query.toLowerCase().split(/\s+/).filter(w => w !== "") : [];
    const all = Array.isArray(families) ? families.filter(f => typeof f === "string" && f.trim() !== "") : [];
    if (typeof chosen === "string" && chosen !== "" && !all.includes(chosen))
        all.push(chosen);
    const unique = Array.from(new Set(all)).sort((a, b) => a.localeCompare(b, undefined, { sensitivity: "base" }));
    const found = unique.filter(f => words.every(w => f.toLowerCase().includes(w)));
    return words.length === 0 ? [""].concat(found) : found;
}
