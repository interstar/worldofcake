package test;

import worldofcake.SequencerCore;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;

/**
    The smallest SequencerCore a core test needs: no model of its own (time passes, nothing moves),
    and lifecycle controls on PAUSE_UID and MUTE_UID. Core tests use it so they name no app.
**/
class QuietSequencer extends SequencerCore implements ISequencerControl {
    public static inline var PAUSE_UID:Int = 1;
    public static inline var MUTE_UID:Int = 2;
    public static inline var OTHER_UID:Int = 3;

    public function new() {
        super(false);
        bindLifecycleControls(PAUSE_UID, MUTE_UID);
    }

    /** As an app's panel handler would: lifecycle values first, nothing else. */
    public function newValue(uid:Int, value:Float):Void applyLifecycleValue(uid, value);

    public function textSubmitted(uid:Int, text:String):Void {}
    public function mouseDragged(uid:Int, point:LocalPoint):Void {}
    public function mouseDown(uid:Int, point:LocalPoint):Void {}
    public function mouseUp(uid:Int, point:LocalPoint):Void {}
    public function buttonPressed(uid:Int):Void {}
    public function keyPressed(uid:Int, key:String):Void {}

    public function reset():Void {}

    public function exportStateJson():String return "{}";

    public function importStateJson(json:String):Void markStateReplaced();
}
