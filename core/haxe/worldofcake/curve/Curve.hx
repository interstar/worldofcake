package worldofcake.curve;

import worldofcake.curve.CurveExprParser;

/** How a point curve joins its points. */
enum PointKind {
    /** Straight lines between points (`interp`). */
    Linear;
    /** Monotone cubic through the points: smooth, and never overshoots them (`smooth`). */
    Smooth;
    /** Each point's value holds until the next point (`hold`). */
    Hold;
}

/** A compiled curve expression. `x` is the only variable. */
enum CurveNode {
    Num(value:Float);
    X;
    Neg(a:CurveNode);
    Add(a:CurveNode, b:CurveNode);
    Sub(a:CurveNode, b:CurveNode);
    Mul(a:CurveNode, b:CurveNode);
    Div(a:CurveNode, b:CurveNode);
    Pow(a:CurveNode, b:CurveNode);
    Fn(name:String, args:Array<CurveNode>);
    Points(kind:PointKind, xs:Array<Float>, ys:Array<Float>);
}

/**
    A curve maps a normalised input `x` (0..1) to a normalised output (0..1).

    A curve is written as a small expression in `x`, and that text is how it is saved:
    `pow(x, 2.5)`, `1 - x`, `steps(x, 8)`, `interp((0,0) (0.5,0.8) (1,1))`. A `y =` prefix is
    allowed and ignored, and empty text means `x`. Curves drawn in an editor are saved as point
    lists (`interp`, `smooth` or `hold`). For text the user types while music plays, use
    `LiveCurve`, which keeps the last good curve when the new text has a mistake.

    The input is clamped to 0..1 before evaluation and the result is clamped to 0..1 after
    (a result that isn't a number, e.g. `log(0)`, gives 0). Where the output goes (0..1,
    -1..1, volts, MIDI 0..127) is decided by whoever uses the curve, not by the curve.
**/
class Curve {
    /** The identity curve's text. */
    public static inline var LINEAR_TEXT:String = "x";

    /** Built-in functions and their argument counts. */
    static var FUNCTIONS:Map<String, Int> = [
        "log" => 1, "ln" => 1, "log10" => 1, "log2" => 1, "exp" => 1, "sqrt" => 1,
        "abs" => 1, "sin" => 1, "cos" => 1, "tan" => 1, "floor" => 1, "ceil" => 1,
        "pow" => 2, "min" => 2, "max" => 2, "steps" => 2, "quant" => 2,
        "clamp" => 3, "mix" => 3
    ];

    /** Named constants. `x` is the input. */
    static var CONSTANTS:Map<String, Float> = ["pi" => Math.PI, "e" => Math.exp(1)];

    /** The text this curve was made from; save this to save the curve. */
    public var text(default, null):String;
    var root:CurveNode;

    function new(text:String, root:CurveNode) {
        this.text = text;
        this.root = root;
    }

    /** The straight curve, `x`. */
    public static function linear():Curve {
        return new Curve(LINEAR_TEXT, X);
    }

    /**
        Compiles `text`. Throws a `CurveError` describing what is wrong (and where) when the text
        isn't a valid curve. Use `tryParse` to get null instead.
    **/
    public static function parse(text:String):Curve {
        // Empty text (or a bare "y =") is the straight curve; the text is kept as written.
        if (text == null) text = "";
        if (~/^\s*(y\s*=)?\s*$/.match(text)) return new Curve(text, X);
        var result = new CurveExprParser(text).parse();
        if (!result.ok) {
            var pos = result.error == null ? 0 : result.error.pos;
            throw new CurveError("Can't read the curve at character " + (pos + 1)
                + (result.error == null ? "" : "; expected " + result.error.expected.join(" or ")), pos);
        }
        return new Curve(text, compile(result.node));
    }

    /** As `parse`, but null when the text isn't a valid curve. */
    public static function tryParse(text:String):Null<Curve> {
        try {
            return parse(text);
        } catch (_:CurveError) {
            return null;
        }
    }

    /** The parse error for `text`, or null when it is a valid curve. Useful for text fields. */
    public static function check(text:String):Null<CurveError> {
        try {
            parse(text);
            return null;
        } catch (e:CurveError) {
            return e;
        }
    }

    /**
        A point curve through `points` (pairs of x and y, in any order), written out as text,
        e.g. `interp((0,0) (0.5,0.8) (1,1))`. This is what curve editors save.
    **/
    public static function fromPoints(points:Array<{x:Float, y:Float}>, ?kind:PointKind):Curve {
        if (kind == null) kind = Linear;
        if (points == null || points.length == 0) throw new CurveError("A point curve needs at least one point", 0);
        var sorted = points.copy();
        haxe.ds.ArraySort.sort(sorted, (a, b) -> a.x < b.x ? -1 : (a.x > b.x ? 1 : 0));
        var parts = [for (p in sorted) "(" + formatNumber(p.x) + "," + formatNumber(p.y) + ")"];
        return parse(pointFunctionName(kind) + "(" + parts.join(" ") + ")");
    }

    /** `x` mapped through the curve. Both are clamped to 0..1. */
    public function map(x:Float):Float {
        if (!(x >= 0.0)) x = 0.0; // also catches NaN
        if (x > 1.0) x = 1.0;
        var y = eval(root, x);
        if (!(y >= 0.0)) return 0.0;
        return y > 1.0 ? 1.0 : y;
    }

    /** `count` (at least 2) evenly spaced values of the curve from x = 0 to x = 1, for drawing or tables. */
    public function sample(count:Int):Array<Float> {
        if (count < 2) count = 2;
        return [for (i in 0...count) map(i / (count - 1))];
    }

    /**
        The curve's points, when it is just a point curve (`interp(...)`, `smooth(...)` or
        `hold(...)`); null otherwise. Editors use this to show draggable points.
    **/
    public function points():Null<Array<{x:Float, y:Float}>> {
        return switch (root) {
            case Points(_, xs, ys): [for (i in 0...xs.length) {x: xs[i], y: ys[i]}];
            default: null;
        }
    }

    /** How the points are joined, when this is just a point curve; null otherwise. */
    public function pointKind():Null<PointKind> {
        return switch (root) {
            case Points(kind, _, _): kind;
            default: null;
        }
    }

    public function isLinear():Bool {
        return root.match(X);
    }

    public function toString():String return text;

    // ---- compiling the parse tree ----

    /** Children that carry meaning; the parser's `_literal` nodes are punctuation. */
    static function parts(node:PNode):Array<PNode> {
        return node.children == null ? [] : [for (c in node.children) if (c.name != "_literal") c];
    }

    static function compile(node:PNode):CurveNode {
        var kids = parts(node);
        return switch (node.name) {
            case "Curve":
                compile(kids[0]);
            case "Sum" | "Product":
                var acc = compile(kids[0]);
                var i = 1;
                while (i + 1 < kids.length) {
                    var rhs = compile(kids[i + 1]);
                    acc = switch (kids[i].text) {
                        case "+": Add(acc, rhs);
                        case "-": Sub(acc, rhs);
                        case "*": Mul(acc, rhs);
                        default: Div(acc, rhs);
                    }
                    i += 2;
                }
                acc;
            case "Neg":
                var inner = compile(kids[0]);
                switch (inner) {
                    case Num(v): Num(-v);
                    default: Neg(inner);
                }
            case "Power":
                kids.length == 1 ? compile(kids[0]) : Pow(compile(kids[0]), compile(kids[1]));
            case "Number":
                Num(Std.parseFloat(node.text));
            case "Name":
                compileName(node);
            case "Call":
                compileCall(node, kids);
            case "PointCurve":
                compilePoints(kids);
            default:
                throw new CurveError("Unexpected '" + node.text + "'", node.start);
        }
    }

    static function compileName(node:PNode):CurveNode {
        var name = node.text;
        if (name == "x") return X;
        if (CONSTANTS.exists(name)) return Num(CONSTANTS.get(name));
        if (FUNCTIONS.exists(name)) throw new CurveError("'" + name + "' is a function; write " + name + "(...)", node.start);
        throw new CurveError("Unknown name '" + name + "' (the only variable is x)", node.start);
    }

    static function compileCall(node:PNode, kids:Array<PNode>):CurveNode {
        var name = kids[0].text;
        if (!FUNCTIONS.exists(name)) throw new CurveError("Unknown function '" + name + "'", node.start);
        var args = [for (i in 1...kids.length) compile(kids[i])];
        var arity = FUNCTIONS.get(name);
        if (args.length != arity) {
            throw new CurveError(name + " takes " + arity + " argument" + (arity == 1 ? "" : "s")
                + ", not " + args.length, node.start);
        }
        return Fn(name, args);
    }

    static function compilePoints(kids:Array<PNode>):CurveNode {
        var kind = switch (kids[0].text) {
            case "smooth": Smooth;
            case "hold": Hold;
            default: Linear;
        }
        var pairs = [for (i in 1...kids.length) {
            var p = parts(kids[i]);
            {x: Std.parseFloat(p[0].text), y: Std.parseFloat(p[1].text)};
        }];
        // Sort by x; stable, so for points sharing an x the later one wins after the earlier.
        haxe.ds.ArraySort.sort(pairs, (a, b) -> a.x < b.x ? -1 : (a.x > b.x ? 1 : 0));
        return Points(kind, [for (p in pairs) p.x], [for (p in pairs) p.y]);
    }

    static function pointFunctionName(kind:PointKind):String {
        return switch (kind) {
            case Linear: "interp";
            case Smooth: "smooth";
            case Hold: "hold";
        }
    }

    /** Short, exact-enough text for a point coordinate: at most 4 decimal places, no trailing zeros. */
    public static function formatNumber(v:Float):String {
        // Built by hand: Std.string differs between targets (exponents, "-0").
        if (!Math.isFinite(v)) return "0";
        var scaled = Math.fround(Math.abs(v) * 10000);
        if (scaled == 0) return "0";
        var whole = Std.string(Std.int(Math.ffloor(scaled / 10000)));
        var frac = Std.string(Std.int(scaled - Math.ffloor(scaled / 10000) * 10000));
        while (frac.length < 4) frac = "0" + frac;
        while (frac.length > 0 && frac.charAt(frac.length - 1) == "0") frac = frac.substr(0, frac.length - 1);
        return (v < 0 ? "-" : "") + whole + (frac.length > 0 ? "." + frac : "");
    }

    // ---- evaluation ----

    static function eval(node:CurveNode, x:Float):Float {
        return switch (node) {
            case Num(v): v;
            case X: x;
            case Neg(a): -eval(a, x);
            case Add(a, b): eval(a, x) + eval(b, x);
            case Sub(a, b): eval(a, x) - eval(b, x);
            case Mul(a, b): eval(a, x) * eval(b, x);
            case Div(a, b): eval(a, x) / eval(b, x);
            case Pow(a, b): Math.pow(eval(a, x), eval(b, x));
            case Fn(name, args): callFunction(name, [for (a in args) eval(a, x)]);
            case Points(kind, xs, ys): evalPoints(kind, xs, ys, x);
        }
    }

    static function callFunction(name:String, a:Array<Float>):Float {
        return switch (name) {
            case "log" | "ln": Math.log(a[0]);
            case "log10": Math.log(a[0]) / Math.log(10);
            case "log2": Math.log(a[0]) / Math.log(2);
            case "exp": Math.exp(a[0]);
            case "sqrt": Math.sqrt(a[0]);
            case "abs": Math.abs(a[0]);
            case "sin": Math.sin(a[0]);
            case "cos": Math.cos(a[0]);
            case "tan": Math.tan(a[0]);
            case "floor": Math.ffloor(a[0]);
            case "ceil": Math.fceil(a[0]);
            case "pow": Math.pow(a[0], a[1]);
            case "min": Math.min(a[0], a[1]);
            case "max": Math.max(a[0], a[1]);
            case "steps": steps(a[0], a[1]);
            case "quant": a[1] > 0 ? Math.fround(a[0] / a[1]) * a[1] : a[0];
            case "clamp": Math.max(a[1], Math.min(a[2], a[0]));
            case "mix": a[0] + (a[1] - a[0]) * a[2];
            default: Math.NaN;
        }
    }

    /**
        `v` (0..1) snapped to `n` evenly spaced levels from 0 to 1, each covering an equal share
        of the input: `steps(x, 2)` is 0 for the lower half and 1 for the upper half.
    **/
    static function steps(v:Float, n:Float):Float {
        var levels = Math.ffloor(n);
        if (levels < 2) return 0.0;
        var i = Math.ffloor(v * levels);
        if (i < 0) i = 0;
        if (i > levels - 1) i = levels - 1;
        return i / (levels - 1);
    }

    static function evalPoints(kind:PointKind, xs:Array<Float>, ys:Array<Float>, x:Float):Float {
        var n = xs.length;
        if (n == 0) return 0.0;
        if (x <= xs[0]) return ys[0];
        if (x >= xs[n - 1]) return ys[n - 1];
        // The segment [xs[i], xs[i+1]) holding x.
        var i = 0;
        while (i + 1 < n && xs[i + 1] <= x) i++;
        var x0 = xs[i], x1 = xs[i + 1], y0 = ys[i], y1 = ys[i + 1];
        var h = x1 - x0;
        if (h <= 0) return y1;
        var t = (x - x0) / h;
        return switch (kind) {
            case Hold: y0;
            case Linear: y0 + (y1 - y0) * t;
            case Smooth:
                var m0 = tangent(xs, ys, i), m1 = tangent(xs, ys, i + 1);
                var t2 = t * t, t3 = t2 * t;
                (2 * t3 - 3 * t2 + 1) * y0 + (t3 - 2 * t2 + t) * h * m0
                    + (-2 * t3 + 3 * t2) * y1 + (t3 - t2) * h * m1;
        }
    }

    /** Fritsch-Carlson tangent at point `i`, so the smooth curve never overshoots its points. */
    static function tangent(xs:Array<Float>, ys:Array<Float>, i:Int):Float {
        var n = xs.length;
        inline function slope(k:Int):Float {
            var dx = xs[k + 1] - xs[k];
            return dx <= 0 ? 0.0 : (ys[k + 1] - ys[k]) / dx;
        }
        if (i == 0) return slope(0);
        if (i == n - 1) return slope(n - 2);
        var a = slope(i - 1), b = slope(i);
        if (a * b <= 0) return 0.0;
        // Weighted harmonic mean of the neighbouring slopes.
        var h0 = xs[i] - xs[i - 1], h1 = xs[i + 1] - xs[i];
        var w1 = 2 * h1 + h0, w2 = h1 + 2 * h0;
        return (w1 + w2) / (w1 / a + w2 / b);
    }
}

/** What is wrong with a curve's text, and where (0-based character position). */
class CurveError {
    public var message(default, null):String;
    public var position(default, null):Int;

    public function new(message:String, position:Int) {
        this.message = message;
        this.position = position;
    }

    public function toString():String return message;
}
