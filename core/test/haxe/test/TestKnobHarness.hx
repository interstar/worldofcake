package test;

import worldofcake.bridge.SequencerHarness;
import worldofcake.curve.KnobScale;

/** A model that remembers the values its knobs receive. */
private class RecordingSequencer extends QuietSequencer {
    public var received:Map<Int, Float> = new Map();
    override public function newValue(uid:Int, value:Float):Void {
        received.set(uid, value);
        super.newValue(uid, value);
    }
}

/**
    The native path for curved knobs: a host sends a knob's position, the harness applies the
    knob's curve, and publishes positions back for the host to show.
**/
class TestKnobHarness {
    static var errors:Int = 0;

    static function check(condition:Bool, message:String):Void {
        if (!condition) {
            trace("ERROR: " + message);
            errors++;
        }
    }

    static function main():Void {
        var model = new RecordingSequencer();
        var scales = [7 => new KnobScale(10, 1000, "logarithmic"), 8 => new KnobScale(0, 10, "1 - x")];
        var harness = new SequencerHarness(model, scales);

        harness.setKnobPosition(7, 0.5);
        check(Math.abs(model.received.get(7) - 100) < 1e-9, "log knob at half turn gives 100: " + model.received.get(7));
        harness.setKnobPosition(8, 0.25);
        check(Math.abs(model.received.get(8) - 7.5) < 1e-9, "inverted knob: " + model.received.get(8));
        harness.setKnobPosition(9, 0.3);
        check(model.received.get(9) == 0.3, "a knob without a scale gets the position unchanged");

        check(Math.abs(harness.knobPosition(7, 100) - 0.5) < 1e-9, "position published for a value");
        check(Math.abs(harness.knobPosition(8, 7.5) - 0.25) < 1e-9, "position for a falling curve");
        check(harness.knobPosition(9, 0.4) == 0.4, "no scale: value passes through");

        var bare = new SequencerHarness(model);
        bare.setKnobPosition(7, 0.5);
        check(model.received.get(7) == 0.5, "harness without scales passes positions through");

        if (errors > 0) {
            trace("TestKnobHarness: " + errors + " failure(s)");
            Sys.exit(1);
        }
        trace("TestKnobHarness: all passed");
    }
}
