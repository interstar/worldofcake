package worldofcake.ui;

/**
    How a pitch-class wheel looks, shared by the OpenFL and web widgets so they
    draw the same thing: 12 segments, C at the top, clockwise in semitones, the
    sharps on a darker base like a keyboard's black keys. A segment is lit in the
    widget's colour by its weight; the last note's segment is outlined and its
    name written in the middle. Plain Haxe (no renderer).
**/
class PitchClassWheelLook {
    public static inline var NATURAL_BASE:Int = 0xFFFFFF;
    public static inline var SHARP_BASE:Int = 0xC9CDD4;
    public static inline var EDGE:Int = 0xB4B9C2;
    public static inline var LABEL:Int = 0x3A3F48;
    public static inline var LABEL_ON_COLOUR:Int = 0xFFFFFF;
    /** Gap between segments, in radians. */
    public static inline var GAP:Float = 0.035;
    /** Inner radius as a fraction of the outer one. */
    public static inline var INNER:Float = 0.5;

    public static inline function isSharp(pc:Int):Bool {
        return pc == 1 || pc == 3 || pc == 6 || pc == 8 || pc == 10;
    }

    /** Outer radius of a wheel in a `w` x `h` cell. */
    public static inline function radius(w:Float, h:Float):Float {
        return Math.max(4.0, Math.min(w, h) * 0.5 - 2.0);
    }

    /** Start and end angle of pitch class `pc` (radians, 0 = right, clockwise on screen, C centred at the top). */
    public static inline function startAngle(pc:Int):Float {
        return -Math.PI * 0.5 + (pc - 0.5) * Math.PI / 6 + GAP * 0.5;
    }

    public static inline function endAngle(pc:Int):Float {
        return -Math.PI * 0.5 + (pc + 0.5) * Math.PI / 6 - GAP * 0.5;
    }

    public static inline function midAngle(pc:Int):Float {
        return -Math.PI * 0.5 + pc * Math.PI / 6;
    }

    /** Opacity of the colour over a segment with this weight (0 = not lit). */
    public static inline function fillAlpha(weight:Float):Float {
        return weight <= 0.02 ? 0.0 : 0.15 + 0.85 * weight;
    }

    /** Whether a segment's label reads better in white. */
    public static inline function labelOnColour(weight:Float):Bool {
        return fillAlpha(weight) > 0.6;
    }

    /** Opacity of the last note's name: full for 2 s, then fading to 0.35 by 8 s. */
    public static function nameAlpha(age:Float):Float {
        if (age <= 2.0) return 1.0;
        if (age >= 8.0) return 0.35;
        return 1.0 - 0.65 * (age - 2.0) / 6.0;
    }

    /** `colour` darkened, for text on a light background. */
    public static function darker(colour:Int, k:Float = 0.7):Int {
        var r = Std.int(((colour >> 16) & 255) * k);
        var g = Std.int(((colour >> 8) & 255) * k);
        var b = Std.int((colour & 255) * k);
        return (r << 16) | (g << 8) | b;
    }
}
