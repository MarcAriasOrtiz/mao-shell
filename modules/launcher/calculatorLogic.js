.pragma library

// The launcher's calculator (COMPONENT_SPECS.md §19.4): its own parser, never
// eval. Pure, so it can be unit tested.
//
// Grammar, lowest precedence first:
//   sum     := product (("+" | "-") product)*
//   product := unary (("*" | "/" | "×" | "÷") unary | implicit "(" ...)*
//   unary   := ("+" | "-") unary | power
//   power   := postfix ("^" | "**") unary          (right associative)
//   postfix := primary "%"*
//   primary := number | "(" sum ")" | "pi" | "π" | "e"
// Implicit products before a parenthesis: "2(3)" and "(2)(3)". Numbers take "." or "," as the
// decimal point ("3,5"), with an optional exponent ("1e3").
// Percentages: "50%" is 0.5; "a + b%" and "a - b%" add or take b percent of
// a ("200 + 10%" is 220), as on a desk calculator.

const MAX_LENGTH = 256;
const MAX_DEPTH = 64;

// Returns { value, error }: error "" or one of "empty", "syntax", "parens",
// "divideByZero", "tooLong", "tooDeep", "notFinite" (translation keys
// launcher.calc.error.<error>).
function evaluate(text) {
    const source = String(text ?? "").trim();
    if (source === "")
        return { value: NaN, error: "empty" };
    if (source.length > MAX_LENGTH)
        return { value: NaN, error: "tooLong" };
    const tokens = tokenize(source);
    if (tokens === null)
        return { value: NaN, error: "syntax" };
    const p = { tokens: tokens, i: 0, depth: 0, error: "" };
    let node;
    try {
        node = sum(p);
    } catch (e) {
        return { value: NaN, error: p.error !== "" ? p.error : "syntax" };
    }
    if (p.i < tokens.length)
        return { value: NaN, error: tokens[p.i].type === ")" ? "parens" : "syntax" };
    const value = node.value;
    if (!isFinite(value))
        return { value: NaN, error: "notFinite" };
    return { value: value === 0 ? 0 : value, error: "" };
}

function tokenize(source) {
    const tokens = [];
    let i = 0;
    while (i < source.length) {
        const c = source[i];
        if (/\s/.test(c)) {
            i++;
            continue;
        }
        const number = /^(\d+([.,]\d*)?|[.,]\d+)([eE][+-]?\d+)?/.exec(source.slice(i));
        if (number) {
            tokens.push({ type: "num", value: Number(number[0].replace(",", ".")) });
            i += number[0].length;
            continue;
        }
        if (source.startsWith("**", i)) {
            tokens.push({ type: "^" });
            i += 2;
            continue;
        }
        const word = /^(pi|π|e)(?![A-Za-z0-9_])/i.exec(source.slice(i));
        if (word) {
            tokens.push({ type: "num", value: word[1].toLowerCase() === "e" ? Math.E : Math.PI });
            i += word[0].length;
            continue;
        }
        const op = { "+": "+", "-": "-", "−": "-", "*": "*", "×": "*", "·": "*", "/": "/", "÷": "/", "^": "^", "%": "%", "(": "(", ")": ")" }[c];
        if (op === undefined)
            return null;
        tokens.push({ type: op });
        i++;
    }
    return tokens;
}

function fail(p, error) {
    p.error = error;
    throw new Error(error);
}

function peek(p) {
    return p.tokens[p.i]?.type ?? "";
}

// A node is { value, percent }: percent is true for "b%" itself, so that a
// sum can apply it to its left side.
function sum(p) {
    let left = product(p);
    while (peek(p) === "+" || peek(p) === "-") {
        const op = p.tokens[p.i++].type;
        const right = product(p);
        const amount = right.percent ? left.value * right.value : right.value;
        left = { value: op === "+" ? left.value + amount : left.value - amount, percent: false };
    }
    return left;
}

function product(p) {
    let left = unary(p);
    for (;;) {
        const t = peek(p);
        if (t === "*" || t === "/") {
            p.i++;
            const right = unary(p);
            if (t === "/" && right.value === 0)
                fail(p, "divideByZero");
            left = { value: t === "*" ? left.value * right.value : left.value / right.value, percent: false };
        } else if (t === "(") {
            left = { value: left.value * unary(p).value, percent: false };
        } else {
            return left;
        }
    }
}

function unary(p) {
    const t = peek(p);
    if (t === "+" || t === "-") {
        p.i++;
        enter(p);
        const operand = unary(p);
        p.depth--;
        return { value: t === "-" ? -operand.value : operand.value, percent: operand.percent };
    }
    return power(p);
}

function power(p) {
    const base = postfix(p);
    if (peek(p) !== "^")
        return base;
    p.i++;
    enter(p);
    const exponent = unary(p);
    p.depth--;
    return { value: Math.pow(base.value, exponent.value), percent: false };
}

function postfix(p) {
    let node = primary(p);
    while (peek(p) === "%") {
        p.i++;
        node = { value: node.value / 100, percent: true };
    }
    return node;
}

function primary(p) {
    const token = p.tokens[p.i];
    if (token === undefined)
        fail(p, "syntax");
    if (token.type === "num") {
        p.i++;
        return { value: token.value, percent: false };
    }
    if (token.type === "(") {
        p.i++;
        enter(p);
        const inner = sum(p);
        p.depth--;
        if (peek(p) !== ")")
            fail(p, "parens");
        p.i++;
        return { value: inner.value, percent: false };
    }
    fail(p, token.type === ")" ? "parens" : "syntax");
}

function enter(p) {
    if (++p.depth > MAX_DEPTH)
        fail(p, "tooDeep");
}

// A result for display: at most 12 significant digits, no trailing zeros,
// `decimal` as the decimal point; very large or small values in exponent form.
function format(value, decimal) {
    if (typeof value !== "number" || !isFinite(value))
        return "";
    const abs = Math.abs(value);
    let text;
    if (abs !== 0 && (abs >= 1e15 || abs < 1e-9))
        text = value.toExponential(8).replace(/\.?0+e/, "e");
    else
        text = String(Number(value.toPrecision(12)));
    return decimal === "," ? text.replace(".", ",") : text;
}

// The calculator's part of a launcher query ("c 2+2" -> "2+2"), or null when
// the query is not in calculator mode. The space is required, so that typing
// an application starting with "c" never switches mode.
function expression(query) {
    const m = /^c\s+/.exec(String(query ?? ""));
    return m ? String(query).slice(m[0].length) : null;
}
