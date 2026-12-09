package worldofcake.bridge;

import worldofcake.ISequencer;
import worldofcake.ISequencerControl;
import worldofcake.curve.KnobScale;

/**
    Shared native-facing lifecycle for one sequencer model. Concrete harnesses
    construct their app model, pass it here, and add only app-specific calls.
**/
class SequencerHarness {
    var sequencer:ISequencer;
    /** Each knob's position-to-value scale, by control ID (the generated `knobScales()`). */
    var knobScales:Map<Int, KnobScale>;

    public function new(sequencer:ISequencer, ?knobScales:Map<Int, KnobScale>) {
        this.sequencer = sequencer;
        this.knobScales = knobScales == null ? new Map() : knobScales;
    }

    public function destroy():Void sequencer = null;

    /**
        A knob turned to `position` (0..1) on a native host. The knob's scale (its curve) turns
        the position into the value the model receives, so hosts never do curve maths.
        Knobs without a scale receive the position unchanged.
    **/
    public function setKnobPosition(uid:Int, position:Float):Void {
        if (sequencer == null || !Std.isOfType(sequencer, ISequencerControl)) return;
        var scale = knobScales.get(uid);
        var control:ISequencerControl = cast sequencer;
        control.newValue(uid, scale == null ? position : scale.valueAt(position));
    }

    /** Where knob `uid` should be turned to (0..1) to show `value`; for hosts that display positions. */
    public function knobPosition(uid:Int, value:Float):Float {
        var scale = knobScales.get(uid);
        return scale == null ? value : scale.positionOf(value);
    }
    public function modelReady():Bool return sequencer != null && sequencer.getModelStatus().ready;
    public function stateRevision():Int return sequencer == null ? 0 : sequencer.getModelStatus().stateRevision;
    public function advanceTime(delta:Float):Void if (sequencer != null) sequencer.advanceTime(delta);
    public function resyncTime(elapsedSeconds:Float):Void if (sequencer != null) sequencer.resyncTime(elapsedSeconds);
    public function resetTransport():Void if (sequencer != null) sequencer.resetTransport();
    public function setTransportRunning(value:Bool):Void if (sequencer != null) sequencer.setTransportRunning(value);
    public function reset():Void if (sequencer != null) sequencer.reset();
    public function setPaused(value:Bool):Void if (sequencer != null) sequencer.setPaused(value);
    public function setMuted(value:Bool):Void if (sequencer != null) sequencer.setMuted(value);
    public function paused():Bool return sequencer != null && sequencer.isPaused();
    public function muted():Bool return sequencer != null && sequencer.isMuted();
    public function controlOutputCount():Int return sequencer == null ? 0 : sequencer.getControlOutputs().length;
    /** Published value (0..1) of a control output; 0 when there is no such output. */
    public function controlOutputValue(index:Int):Float {
        if (sequencer == null) return 0.0;
        var outputs = sequencer.getControlOutputs();
        return index < 0 || index >= outputs.length ? 0.0 : outputs[index].published;
    }
    public function logicalTime():Float return sequencer == null ? 0.0 : sequencer.getLogicalTime();
    public function exportStateJson():String return sequencer == null ? "{}" : sequencer.exportStateJson();
    public function importStateJson(json:String):Void if (sequencer != null) sequencer.importStateJson(json);
}
