package worldofcake.web;

import worldofcake.BasePoint;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencer;

/** One musical event as a plain JS object (see `WebSupport.drain`). */
typedef WebEvent = {
    /** Model time in seconds. */
    var time:Float;
    /** `EventType`: 0 NoteOn, 1 ControlChange, 2 NoteOff. */
    var type:Int;
    var channel:Int;
    /** Note number (notes) or controller number (CC). */
    var data2:Int;
    /** Velocity (note-on) or 7-bit value (CC). */
    var data3:Int;
    /** Note length in seconds for note-ons from `emitNote`; 0 when unknown. */
    var duration:Float;
}

/**
    Shared helpers for the web (JavaScript) target. App classes under
    `apps/<app>/web/` extend their bridge harness and use these to hand plain
    JS data to the host page; there is no OpenFL here.
**/
class WebSupport {
    /** Remove and return every queued event, oldest first. */
    public static function drain(sequencer:ISequencer):Array<WebEvent> {
        var out:Array<WebEvent> = [];
        if (sequencer == null) return out;
        while (sequencer.hasEventBefore(Math.POSITIVE_INFINITY)) {
            var e = sequencer.getNextEvent();
            out.push({
                time: e.timestamp,
                type: (e.type : Int),
                channel: e.data1,
                data2: e.data2,
                data3: e.data3,
                duration: e.duration
            });
        }
        return out;
    }

    /** Published value (0..1) of every control output, in EDN `:outputs` order. */
    public static function outputs(sequencer:ISequencer):Array<Float> {
        if (sequencer == null) return [];
        return [for (o in sequencer.getControlOutputs()) o.published];
    }

    /** Every display source's data at the current model time, in `getDisplaySources()` order (a snapshot's `displays`). */
    public static function displays(sequencer:ISequencer):Array<Dynamic> {
        if (sequencer == null) return [];
        var time = sequencer.getLogicalTime();
        return [for (d in sequencer.getDisplaySources()) d.data(time)];
    }

    /** Control output ids, in the same order as `outputs`. */
    public static function outputIds(sequencer:ISequencer):Array<String> {
        if (sequencer == null) return [];
        return [for (o in sequencer.getControlOutputs()) o.id];
    }

    /** A seed for a new world when the host gives none. */
    public static function randomSeed():Int {
        return Std.int(Math.random() * 2147483646) + 1;
    }

    /** Web panels work in panel space: window points are panel points (the canvas is scaled instead). */
    public static function identityMapper(width:Float, height:Float):CoordinateMapper {
        return new CoordinateMapper(new BasePoint(0, 0), new BasePoint(width, height),
            new BasePoint(0, 0), new BasePoint(width, height));
    }
}
