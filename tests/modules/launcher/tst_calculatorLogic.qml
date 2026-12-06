import QtQuick
import QtTest
import "../../../modules/launcher/calculatorLogic.js" as Calc

TestCase {
    name: "CalculatorLogic"

    function value(text) {
        const r = Calc.evaluate(text);
        compare(r.error, "", text);
        return r.value;
    }

    function error(text) {
        return Calc.evaluate(text).error;
    }

    function test_arithmetic() {
        compare(value("2+2"), 4);
        compare(value("2 + 3 * 4"), 14);
        compare(value("(2 + 3) * 4"), 20);
        compare(value("10 / 4"), 2.5);
        compare(value("3,5 * 2"), 7);
        compare(value(".5 + ,5"), 1);
        compare(value("7 × 6 ÷ 3 − 1"), 13);
        compare(value("2(3 + 1)"), 8);
        compare(value("(1)(2)"), 2);
        compare(value("1e3 + 1"), 1001);
        fuzzyCompare(value("pi * 2"), 2 * Math.PI, 1e-12);
        fuzzyCompare(value("e"), Math.E, 1e-12);
        compare(value("--3"), 3);
        compare(value("0 * -1"), 0);
    }

    function test_powers() {
        compare(value("2^10"), 1024);
        compare(value("2**3"), 8);
        compare(value("2^3^2"), 512);
        compare(value("-2^2"), -4);
        compare(value("(-2)^2"), 4);
        compare(value("2^-1"), 0.5);
    }

    function test_percentages() {
        compare(value("50%"), 0.5);
        compare(value("200 + 10%"), 220);
        compare(value("200 - 25%"), 150);
        compare(value("200 * 10%"), 20);
        compare(value("10% * 50"), 5);
        compare(value("(50 + 50)%"), 1);
    }

    function test_errors() {
        compare(error(""), "empty");
        compare(error("   "), "empty");
        compare(error("2 +"), "syntax");
        compare(error("2 3"), "syntax");
        compare(error("(2 + 3"), "parens");
        compare(error("2 + 3)"), "parens");
        compare(error("1 / 0"), "divideByZero");
        compare(error("1 / (2 - 2)"), "divideByZero");
        compare(error("10^400"), "notFinite");
        compare(error("(-8)^(1/3)"), "notFinite");
    }

    // Hostile input: code, very long or deeply nested expressions.
    function test_hostile() {
        compare(error("alert(1)"), "syntax");
        compare(error("Math.PI"), "syntax");
        compare(error("constructor"), "syntax");
        compare(error("2; rm -rf ~"), "syntax");
        compare(error("$(reboot)"), "syntax");
        compare(error("__proto__"), "syntax");
        compare(error("1".repeat(300)), "tooLong");
        compare(error("(".repeat(100) + "1" + ")".repeat(100)), "tooDeep");
        compare(error("-".repeat(100) + "1"), "tooDeep");
        compare(error("2^".repeat(80) + "2"), "tooDeep");
        compare(value("(".repeat(30) + "1" + ")".repeat(30)), 1);
    }

    function test_format() {
        compare(Calc.format(0.1 + 0.2, "."), "0.3");
        compare(Calc.format(2.5, ","), "2,5");
        compare(Calc.format(1 / 3, "."), "0.333333333333");
        compare(Calc.format(1e20, "."), "1e+20");
        compare(Calc.format(1234567, "."), "1234567");
        compare(Calc.format(NaN, "."), "");
    }

    function test_mode() {
        compare(Calc.expression("c 2+2"), "2+2");
        compare(Calc.expression("c   "), "");
        compare(Calc.expression("c"), null);
        compare(Calc.expression("chrome"), null);
        compare(Calc.expression(" c 2"), null);
    }
}
