package worldofcake.curve;

import worldofcake.curve.Curve;

/**
    The curve a control is using, safe to edit while music plays.

    `setText` swaps the curve only when the new text is valid. When it has a mistake the
    previous curve stays in use, and the bad text and its error are kept for the UI to show
    (e.g. a red field with the message) until the text is fixed. `map` never throws.

    Save `text` (the curve in use), not `draftText`, so a saved state always reloads.
**/
class LiveCurve {
    /** The curve in use. */
    public var curve(default, null):Curve;
    /** The text last given to `setText`, valid or not; what a text field should show. */
    public var draftText(default, null):String;
    /** What is wrong with `draftText`, or null when it is the curve in use. */
    public var error(default, null):Null<CurveError>;

    /** Starts with `text`; invalid or missing text starts as the straight curve (with the error kept). */
    public function new(?text:String) {
        curve = Curve.linear();
        draftText = curve.text;
        error = null;
        if (text != null) setText(text);
    }

    /** The text of the curve in use; this is what to save. */
    public var text(get, never):String;
    function get_text():String return curve.text;

    /** True when the draft text has a mistake and an older curve is still in use. */
    public var hasError(get, never):Bool;
    function get_hasError():Bool return error != null;

    /**
        Tries `text`. Valid text becomes the curve in use; invalid text leaves the curve as it
        was. Returns the error, or null when the curve changed.
    **/
    public function setText(text:String):Null<CurveError> {
        draftText = text == null ? "" : text;
        try {
            curve = Curve.parse(draftText);
            error = null;
        } catch (e:CurveError) {
            error = e;
        } catch (e:Dynamic) {
            // The parser shouldn't throw anything else, but a live set must not stop for it.
            error = new CurveError("Can't read the curve: " + Std.string(e), 0);
        }
        return error;
    }

    /** Uses `curve` directly (e.g. from an editor's `Curve.fromPoints`), clearing any error. */
    public function setCurve(curve:Curve):Void {
        if (curve == null) return;
        this.curve = curve;
        draftText = curve.text;
        error = null;
    }

    /** `x` through the curve in use; see `Curve.map`. */
    public inline function map(x:Float):Float return curve.map(x);
}
