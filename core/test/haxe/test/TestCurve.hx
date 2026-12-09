package test;

import worldofcake.curve.Curve;
import worldofcake.curve.LiveCurve;
import worldofcake.curve.KnobScale;

/** Curve expressions: parsing, evaluation, clamping, point curves and errors. */
class TestCurve {
    static var errors:Int = 0;

    static function check(condition:Bool, message:String):Void {
        if (!condition) {
            trace("ERROR: " + message);
            errors++;
        }
    }

    static function near(a:Float, b:Float, message:String):Void {
        check(Math.abs(a - b) < 1e-9, message + " (got " + a + ", expected " + b + ")");
    }

    static function curve(text:String):Curve {
        var c = Curve.tryParse(text);
        check(c != null, "parses: " + text + (c == null ? " -- " + Curve.check(text) : ""));
        return c == null ? Curve.linear() : c;
    }

    static function main():Void {
        // Identity and simple shapes.
        var lin = Curve.linear();
        check(lin.isLinear(), "linear() is linear");
        near(lin.map(0.3), 0.3, "linear passes x through");
        near(curve("x").map(0.7), 0.7, "'x' is linear");
        check(curve("x").isLinear(), "'x' is recognised as linear");
        near(curve("1 - x").map(0.0), 1.0, "invert at 0");
        near(curve("1 - x").map(1.0), 0.0, "invert at 1");
        near(curve("x^2").map(0.5), 0.25, "square");
        near(curve("pow(x, 3)").map(0.5), 0.125, "pow");
        near(curve("y = x * x").map(0.5), 0.25, "y = prefix is optional");
        near(curve("  sqrt( x )  ").map(0.25), 0.5, "spaces allowed");

        // Precedence: unary minus binds looser than ^, left-associative - and /.
        near(curve("1 - x^2").map(0.5), 0.75, "^ before -");
        near(curve("1 + -x^2").map(0.5), 0.75, "-x^2 is -(x^2)");
        near(curve("1 - 0.5 - 0.25").map(0), 0.25, "- is left-associative");
        near(curve("1 / 2 / 4").map(0), 0.125, "/ is left-associative");
        near(curve("0.5 + 0.25 * 2 - 0.5").map(0), 0.5, "* before +");
        near(curve("(0.5 + 0.25) * 0.5").map(0), 0.375, "parentheses");
        near(curve("x ^ 2 ^ 0.5").map(0.25), Math.pow(0.25, Math.pow(2, 0.5)), "^ is right-associative");
        near(curve("2.5e-1").map(0), 0.25, "exponent notation");
        near(curve(".5").map(0), 0.5, "leading decimal point");

        // Functions and constants.
        near(curve("exp(x) - 1").map(Math.log(1.5)), 0.5, "exp");
        near(curve("log(e)").map(0), 1.0, "log is natural, e is a constant");
        near(curve("log10(100) / 4").map(0), 0.5, "log10");
        near(curve("log2(x * 4) / 2").map(0.5), 0.5, "log2");
        near(curve("sin(x * pi / 2)").map(1), 1.0, "sin and pi");
        near(curve("clamp(x * 2 - 0.5, 0.2, 0.8)").map(0.1), 0.2, "clamp low");
        near(curve("mix(0.2, 0.6, x)").map(0.5), 0.4, "mix");
        near(curve("min(x, 0.3)").map(0.9), 0.3, "min");
        near(curve("quant(x, 0.25)").map(0.6), 0.5, "quant");
        near(curve("steps(x, 2)").map(0.49), 0.0, "steps lower half");
        near(curve("steps(x, 2)").map(0.5), 1.0, "steps upper half");
        near(curve("steps(x, 5)").map(1.0), 1.0, "steps reaches 1");
        near(curve("steps(x, 5)").map(0.45), 0.5, "steps middle level");

        // Range: input and output clamped; non-numbers give 0.
        near(curve("x * 3").map(0.5), 1.0, "output clamped above");
        near(curve("x - 2").map(0.5), 0.0, "output clamped below");
        near(curve("x").map(1.7), 1.0, "input clamped above");
        near(curve("x").map(-3), 0.0, "input clamped below");
        near(curve("x").map(Math.NaN), 0.0, "NaN input");
        near(curve("log(x)").map(0), 0.0, "log(0) gives 0");
        near(curve("sqrt(x - 1)").map(0.5), 0.0, "NaN result gives 0");
        near(curve("3 * log(x) + 2").map(1), 1.0, "the example from the design discussion");

        // Point curves.
        var p = curve("interp((0,0) (0.5,0.8) (1,1))");
        near(p.map(0.25), 0.4, "interp between points");
        near(p.map(0.75), 0.9, "interp second segment");
        near(p.map(0.5), 0.8, "interp at a point");
        near(curve("interp([(0,0), (0.1,0.5) (0.2,0.8) (0.3,0.9)])").map(0.9), 0.9, "brackets and commas; holds the last value");
        near(curve("interp((1,0) (0,1))").map(0.25), 0.75, "points are sorted by x");
        near(curve("interp((0.2,0.3) (1,1))").map(0.1), 0.3, "holds the first value before the first point");
        near(curve("hold((0,0.1) (0.5,0.6) (1,1))").map(0.4), 0.1, "hold keeps the previous point's value");
        near(curve("hold((0,0.1) (0.5,0.6) (1,1))").map(0.5), 0.6, "hold switches at the point");
        var s = curve("smooth((0,0) (0.3,0.6) (0.6,0.6) (1,1))");
        near(s.map(0.3), 0.6, "smooth passes through its points");
        var monotone = true;
        for (i in 0...101) {
            var x = 0.3 + 0.3 * i / 100;
            var y = s.map(x);
            if (Math.abs(y - 0.6) > 1e-9) monotone = false;
        }
        check(monotone, "smooth doesn't overshoot between equal points");
        var rising = true, prev = -1.0;
        var r = curve("smooth((0,0) (0.1,0.7) (0.5,0.75) (1,1))");
        for (i in 0...201) {
            var y = r.map(i / 200);
            if (y < prev - 1e-12) rising = false;
            prev = y;
        }
        check(rising, "smooth through rising points rises");
        near(curve("1 - interp((0,0) (1,1))").map(0.25), 0.75, "point curves compose with expressions");
        near(curve("interp((0,-1) (1,2))").map(0.5), 0.5, "point values outside 0..1 are allowed, output clamped");

        var pts = p.points();
        check(pts != null && pts.length == 3 && pts[1].x == 0.5 && pts[1].y == 0.8, "points() returns the points");
        check(p.pointKind() == Linear, "pointKind of interp");
        check(curve("x^2").points() == null, "points() is null for formulas");

        // Writing point curves as text (what editors save) round-trips.
        var drawn = Curve.fromPoints([{x: 1, y: 1}, {x: 0, y: 0}, {x: 0.33333, y: 0.123456}], Smooth);
        check(drawn.text == "smooth((0,0) (0.3333,0.1235) (1,1))", "fromPoints text: " + drawn.text);
        check(Curve.parse(drawn.text).pointKind() == Smooth, "fromPoints round-trips");
        check(Curve.fromPoints([{x: 0, y: 1}, {x: 1, y: 0}]).text == "interp((0,1) (1,0))", "fromPoints defaults to interp");
        check(Curve.formatNumber(-0.00001) == "0", "formatNumber has no -0");
        check(Curve.formatNumber(0.0001) == "0.0001", "formatNumber has no exponent");
        check(Curve.formatNumber(-2.5) == "-2.5", "formatNumber negative");
        check(Curve.formatNumber(12) == "12", "formatNumber integer");

        // Sampling.
        var samples = curve("x^2").sample(5);
        check(samples.length == 5, "sample count");
        near(samples[2], 0.25, "sample middle");

        // Errors say what is wrong.
        for (bad in ["x +", "2 x", "foo(x)", "y", "log", "pow(x)", "steps(x, 2, 3)", "interp()", "interp((0,0) (1))", "x)", "y = x +"]) {
            var e = Curve.check(bad);
            check(e != null, "rejects: '" + bad + "'");
        }
        var unknown = Curve.check("2 * foo(x)");
        check(unknown != null && unknown.message.indexOf("foo") >= 0 && unknown.position == 4, "unknown function is named and placed: " + unknown);
        var variable = Curve.check("x + t");
        check(variable != null && variable.message.indexOf("'t'") >= 0, "unknown variable is named: " + variable);
        var arity = Curve.check("pow(x)");
        check(arity != null && arity.message.indexOf("2 arguments") >= 0, "wrong argument count: " + arity);
        var syntax = Curve.check("x + * 2");
        check(syntax != null && syntax.position == 4, "syntax error position: " + (syntax == null ? "none" : "" + syntax.position));
        check(Curve.tryParse("x +") == null, "tryParse gives null for bad text");

        // Empty text is the straight curve, and keeps its text as written.
        for (empty in ["", "   ", "y =", " y=  ", null]) {
            var c = Curve.tryParse(empty);
            check(c != null && c.isLinear(), "empty text is linear: '" + empty + "'");
            if (c != null) near(c.map(0.3), 0.3, "empty text passes x through");
        }

        // LiveCurve: a mistake while editing keeps the previous curve playing.
        var live = new LiveCurve();
        check(live.curve.isLinear() && !live.hasError, "LiveCurve starts linear");
        check(live.setText("x^2") == null, "valid text accepted");
        near(live.map(0.5), 0.25, "valid text in use");
        var err = live.setText("x^2 +");
        check(err != null && live.hasError, "mistake reported");
        near(live.map(0.5), 0.25, "previous curve still in use after a mistake");
        check(live.text == "x^2", "text to save is the curve in use");
        check(live.draftText == "x^2 +", "draft keeps what was typed");
        live.setText("foo(x)");
        near(live.map(0.5), 0.25, "unknown function also keeps the previous curve");
        check(live.setText("1 - x") == null && !live.hasError, "fixing the text clears the error");
        near(live.map(0.25), 0.75, "fixed text in use");
        live.setText("");
        check(live.curve.isLinear() && !live.hasError, "clearing the text gives the straight curve");
        live.setCurve(Curve.fromPoints([{x: 0, y: 1}, {x: 1, y: 0}]));
        near(live.map(0.25), 0.75, "setCurve from an editor");
        var badStart = new LiveCurve("pow(");
        check(badStart.curve.isLinear() && badStart.hasError && badStart.draftText == "pow(", "invalid starting text: linear, error kept");
        near(new LiveCurve("x^3").map(0.5), 0.125, "valid starting text");

        // KnobScale: knob position <-> value. Logarithmic must match the old formula exactly.
        for (range in [{lo: 10.0, hi: 1000.0}, {lo: 0.005, hi: 2.0}, {lo: 0.25, hi: 40.0}, {lo: 0.1, hi: 4.0}]) {
            var log = new KnobScale(range.lo, range.hi, "logarithmic");
            check(!log.isLinear(), "logarithmic is curved");
            for (i in 0...11) {
                var p = i / 10;
                var old = range.lo * Math.pow(range.hi / range.lo, p);
                var v = log.valueAt(p);
                check(Math.abs(v - old) <= 1e-12 * old, "log value at " + p + " for " + range.lo + ".." + range.hi + ": " + v + " vs " + old);
                var back = log.positionOf(v);
                check(Math.abs(back - p) < 1e-9, "log position round-trips at " + p + ": " + back);
                var oldPosition = Math.log(v / range.lo) / Math.log(range.hi / range.lo);
                check(Math.abs(back - oldPosition) < 1e-9, "log position matches the old formula at " + p);
            }
        }
        var lin = new KnobScale(1, 127, "linear");
        check(lin.isLinear(), "linear knob");
        near(lin.valueAt(0.5), 64, "linear value");
        near(lin.positionOf(64), 0.5, "linear position");
        near(lin.positionOf(500), 1.0, "position clamped above");
        near(lin.positionOf(-5), 0.0, "position clamped below");
        check(new KnobScale(1, 2, null).isLinear() && new KnobScale(1, 2, "").isLinear(), "no mapping is linear");
        check(new KnobScale(0, 2, "logarithmic").isLinear(), "logarithmic with minimum 0 falls back to linear");
        var sq = new KnobScale(0, 10, "pow(x, 2)");
        near(sq.valueAt(0.5), 2.5, "curve expression knob");
        check(Math.abs(sq.positionOf(2.5) - 0.5) < 1e-9, "curve expression inverse");
        var inv = new KnobScale(0, 10, "1 - x");
        near(inv.valueAt(0.25), 7.5, "inverted knob");
        check(Math.abs(inv.positionOf(7.5) - 0.25) < 1e-9, "inverted knob inverse (falling curve)");
        var stepped = new KnobScale(0, 4, "steps(x, 5)");
        near(stepped.valueAt(0.5), 2, "stepped knob");
        near(stepped.valueAt(stepped.positionOf(3)), 3, "stepped knob: the position found shows the value");
        var capped = new KnobScale(0, 10, "x * 0.5");
        near(capped.positionOf(9), 1.0, "value beyond the curve's reach: nearest position");
        check(sq.setCurveText("x^3 +") != null && Math.abs(sq.valueAt(0.5) - 2.5) < 1e-12, "bad curve text keeps the knob's curve");
        check(sq.setCurveText("logarithmic") == null && sq.isLinear(), "logarithmic on a 0.. range is linear");
        check(sq.setCurveText("x^3") == null, "new curve accepted");
        near(sq.valueAt(0.5), 1.25, "new curve in use");
        check(Math.abs(sq.positionOf(1.25) - 0.5) < 1e-9, "inverse follows the new curve (cache invalidated)");

        if (errors > 0) {
            trace("TestCurve: " + errors + " failure(s)");
            Sys.exit(1);
        }
        trace("TestCurve: all passed");
    }
}
