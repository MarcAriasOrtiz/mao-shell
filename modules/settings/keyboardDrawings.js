.pragma library

// Drawings of common keyboard layouts (P5-029): the label of each key of the
// four character rows, as printed on the keys (the letter or the unshifted
// symbol). ISO keyboards have a key left of Z and the Enter key two rows
// high (the key before it is on the home row); ANSI (US) a key above Enter.
// Layouts without a drawing are shown by name only.

const ROWS = {
    us: { iso: false, rows: [
        "` 1 2 3 4 5 6 7 8 9 0 - =",
        "Q W E R T Y U I O P [ ] \\",
        "A S D F G H J K L ; '",
        "Z X C V B N M , . /"
    ] },
    gb: { iso: true, rows: [
        "` 1 2 3 4 5 6 7 8 9 0 - =",
        "Q W E R T Y U I O P [ ]",
        "A S D F G H J K L ; ' #",
        "\\ Z X C V B N M , . /"
    ] },
    es: { iso: true, rows: [
        "º 1 2 3 4 5 6 7 8 9 0 ' ¡",
        "Q W E R T Y U I O P ` +",
        "A S D F G H J K L Ñ ´ Ç",
        "< Z X C V B N M , . -"
    ] },
    latam: { iso: true, rows: [
        "| 1 2 3 4 5 6 7 8 9 0 ' ¿",
        "Q W E R T Y U I O P ´ +",
        "A S D F G H J K L Ñ { }",
        "< Z X C V B N M , . -"
    ] },
    fr: { iso: true, rows: [
        "² & É \" ' ( - È _ Ç À ) =",
        "A Z E R T Y U I O P ^ $",
        "Q S D F G H J K L M Ù *",
        "< W X C V B N , ; : !"
    ] },
    de: { iso: true, rows: [
        "^ 1 2 3 4 5 6 7 8 9 0 ß ´",
        "Q W E R T Z U I O P Ü +",
        "A S D F G H J K L Ö Ä #",
        "< Y X C V B N M , . -"
    ] },
    it: { iso: true, rows: [
        "\\ 1 2 3 4 5 6 7 8 9 0 ' Ì",
        "Q W E R T Y U I O P È +",
        "A S D F G H J K L Ò À Ù",
        "< Z X C V B N M , . -"
    ] },
    pt: { iso: true, rows: [
        "\\ 1 2 3 4 5 6 7 8 9 0 ' «",
        "Q W E R T Y U I O P + ´",
        "A S D F G H J K L Ç º ~",
        "< Z X C V B N M , . -"
    ] }
};

// The drawing of a layout ({ iso, rows: [[labels]] }), or null. Variants
// share their layout's drawing only when they keep its keys (none here:
// a variant is drawn as its layout only for the plain one).
function drawingOf(layout, variant) {
    if ((variant ?? "") !== "")
        return null;
    const d = ROWS[layout];
    return d ? { iso: d.iso, rows: d.rows.map(r => r.split(" ")) } : null;
}

function has(layout, variant) {
    return drawingOf(layout, variant) !== null;
}

// The keys of a drawing, row by row: [[{ label, w, mod }]], `w` in key
// widths (15 per row), `mod` for keys that are not characters.
function keys(drawing) {
    if (drawing === null)
        return [];
    const chars = row => row.map(l => ({ label: l, w: 1, mod: false }));
    const mod = (label, w) => ({ label: label, w: w, mod: true });
    const r = drawing.rows;
    if (drawing.iso)
        return [
            chars(r[0]).concat([mod("⌫", 2)]),
            [mod("⇥", 1.5)].concat(chars(r[1]), [mod("↵", 1.5)]),
            [mod("⇪", 1.75)].concat(chars(r[2]), [mod("", 1.25)]),
            [mod("⇧", 1.25)].concat(chars(r[3]), [mod("⇧", 2.75)]),
            [mod("Ctrl", 1.25), mod("", 1.25), mod("Alt", 1.25), mod("", 6.25), mod("AltGr", 1.25), mod("", 1.25), mod("", 1.25), mod("Ctrl", 1.25)]
        ];
    const last = chars(r[1]);
    last[last.length - 1].w = 1.5;
    return [
        chars(r[0]).concat([mod("⌫", 2)]),
        [mod("⇥", 1.5)].concat(last),
        [mod("⇪", 1.75)].concat(chars(r[2]), [mod("↵", 2.25)]),
        [mod("⇧", 2.25)].concat(chars(r[3]), [mod("⇧", 2.75)]),
        [mod("Ctrl", 1.25), mod("", 1.25), mod("Alt", 1.25), mod("", 6.25), mod("Alt", 1.25), mod("", 1.25), mod("", 1.25), mod("Ctrl", 1.25)]
    ];
}
