package worldofcake.curve;

/** What a curve control shows: the curve in use, the text last typed, and any mistake in it. */
typedef CurveState = {
    /** The curve's text in use (what is saved). */
    var text:String;
    /** The text last submitted, valid or not: what a text field should show. */
    var draft:String;
    /** What is wrong with `draft`, or null when it is the curve in use. */
    var error:Null<String>;
    /** Where the control's input is now (0..1), for a marker on the curve; NaN when there is none. */
    var input:Float;
}

/**
    A model with curves that curve buttons can show. A curve button finds its curve by its
    control ID and changes it by submitting text (`ISequencerControl.textSubmitted`), so the
    same button works in any app, and native hosts can change curves through the text command.
**/
interface ICurveSource {
    /** The state of the curve behind control `uid`, or null when there is none. */
    function curveState(uid:Int):Null<CurveState>;
}
