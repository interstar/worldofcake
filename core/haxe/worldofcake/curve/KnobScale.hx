package worldofcake.curve;

import worldofcake.curve.Curve;

/**
    How a knob's position (0..1, where it is turned to) becomes a value in model units, and back.

    `value = minimum + curve(position) * (maximum - minimum)`.

    This is the only place knob mappings are worked out. Every target uses it: OpenFL and web
    knobs directly, and native hosts (Rack, JUCE) through their harness, which receives raw
    knob positions and publishes positions back for the host to show. So a curve behaves the
    same on every target, and changing it needs no native code.

    The curve is a `LiveCurve`, so a user editing it while music plays never breaks it.
**/
class KnobScale {
    public var minimum(default, null):Float;
    public var maximum(default, null):Float;
    public var curve(default, null):LiveCurve;

    /** Samples used to find the region of an inverse before refining it. */
    static inline var INVERSE_SAMPLES:Int = 256;
    static inline var INVERSE_STEPS:Int = 48;

    var cachedValue:Float = Math.NaN;
    var cachedPosition:Float = 0.0;
    var cachedCurveText:String = null;

    /**
        `curve` is "linear" (or empty/null), "logarithmic" (equal turns multiply the value by
        equal ratios; needs 0 < minimum < maximum, otherwise linear), or a curve expression
        (see `Curve`).
    **/
    public function new(minimum:Float, maximum:Float, ?curve:String) {
        this.minimum = minimum;
        this.maximum = maximum;
        this.curve = new LiveCurve(curveTextFor(curve, minimum, maximum));
    }

    /**
        The curve expression for a knob's mapping: "linear" and "logarithmic" are names for
        built-in shapes, anything else is already an expression.
    **/
    public static function curveTextFor(mapping:String, minimum:Float, maximum:Float):String {
        if (mapping == null) return Curve.LINEAR_TEXT;
        return switch (StringTools.trim(mapping)) {
            case "" | "linear": Curve.LINEAR_TEXT;
            case "logarithmic": logarithmicText(minimum, maximum);
            default: mapping;
        }
    }

    /**
        `minimum * (maximum/minimum)^position`, written as a 0..1 curve: (r^x - 1) / (r - 1)
        with r = maximum / minimum. Linear when the range can't be logarithmic.
    **/
    public static function logarithmicText(minimum:Float, maximum:Float):String {
        if (!(minimum > 0.0) || !(maximum > minimum)) return Curve.LINEAR_TEXT;
        var ratio = maximum / minimum;
        return "(pow(" + numberText(ratio) + ", x) - 1) / " + numberText(ratio - 1);
    }

    /** A number as curve text, with all the precision a Float holds on every target. */
    static function numberText(v:Float):String {
        var s = Std.string(v);
        // Std.string may give "1e+21"; the grammar reads that, but some targets give "inf"/"nan".
        return Math.isFinite(v) ? s : "1";
    }

    /** Replaces the curve (keeps the old one if `text` has a mistake). Returns the error, if any. */
    public function setCurveText(text:String):Null<CurveError> {
        return curve.setText(curveTextFor(text, minimum, maximum));
    }

    public function isLinear():Bool return curve.curve.isLinear();

    /** The value at knob position `position` (clamped to 0..1). */
    public function valueAt(position:Float):Float {
        return minimum + curve.map(position) * (maximum - minimum);
    }

    /**
        The knob position showing `value`. Exact for linear knobs; for curves, found
        numerically (to about 1e-12) on the first stretch of the curve that reaches the value,
        or the nearest position when no position reaches it exactly (e.g. a value outside a
        curve's range). Repeated calls with the same value are cached.
    **/
    public function positionOf(value:Float):Float {
        var span = maximum - minimum;
        if (span == 0 || !Math.isFinite(value)) return 0.0;
        var target = (value - minimum) / span;
        if (isLinear()) return target < 0 ? 0.0 : (target > 1 ? 1.0 : target);
        var text = curve.text;
        if (value == cachedValue && text == cachedCurveText) return cachedPosition;
        var position = inverse(target);
        cachedValue = value;
        cachedCurveText = text;
        cachedPosition = position;
        return position;
    }

    function inverse(target:Float):Float {
        var prevX = 0.0;
        var prevY = curve.map(0.0);
        if (prevY == target) return 0.0;
        var bestX = 0.0;
        var bestErr = Math.abs(prevY - target);
        for (i in 1...INVERSE_SAMPLES + 1) {
            var x = i / INVERSE_SAMPLES;
            var y = curve.map(x);
            var err = Math.abs(y - target);
            if (err < bestErr) {
                bestErr = err;
                bestX = x;
            }
            if ((prevY - target) * (y - target) <= 0) return refine(prevX, x, prevY < y, target);
            prevX = x;
            prevY = y;
        }
        return bestX;
    }

    /** Bisection between `lo` and `hi`, where the curve crosses `target`. */
    function refine(lo:Float, hi:Float, rising:Bool, target:Float):Float {
        for (_ in 0...INVERSE_STEPS) {
            var mid = (lo + hi) * 0.5;
            var below = curve.map(mid) < target;
            if (below == rising) lo = mid else hi = mid;
        }
        // At a jump (e.g. steps) the two ends show different values; take the one nearer the target.
        return Math.abs(curve.map(lo) - target) <= Math.abs(curve.map(hi) - target) ? lo : hi;
    }
}
