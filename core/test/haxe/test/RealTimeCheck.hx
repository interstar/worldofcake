package test;

import worldofcake.ISequencer;

/**
    Speeds are defined in real time: the same simulated second must give the same result whether a
    host ticks every millisecond (OpenFL, VST), every 1/60 s (Rack) or every 100 ms, so a knob means
    the same speed on every platform. Each app's real-time test (apps/<app>/test) uses these checks.
**/
class RealTimeCheck {
    public static var errors:Int = 0;
    public static var STEPS = [0.001, 1.0 / 60.0, 0.1];

    public static function check(condition:Bool, message:String):Void {
        if (!condition) {
            trace("ERROR: " + message);
            errors++;
        }
    }

    public static function run(model:ISequencer, seconds:Float, step:Float):Void {
        var t = 0.0;
        while (t < seconds - 1e-9) {
            var dt = Math.min(step, seconds - t);
            model.advanceTime(dt);
            t += dt;
        }
    }

    /** Runs a fresh model at each host step size and compares the fingerprints. */
    public static function sameAtEveryStep(label:String, make:Void->ISequencer, fingerprint:ISequencer->Array<Float>, tolerance:Float):Void {
        var reference:Array<Float> = null;
        for (step in STEPS) {
            var model = make();
            run(model, 1.0, step);
            check(Math.abs(model.getLogicalTime() - 1.0) < 1e-9, label + ": one second of model time at step " + step);
            var print = fingerprint(model);
            if (reference == null) {
                reference = print;
                continue;
            }
            check(print.length == reference.length, label + ": fingerprint length differs at step " + step);
            var worst = 0.0;
            for (i in 0...print.length) worst = Math.max(worst, Math.abs(print[i] - reference[i]));
            check(worst <= tolerance, label + ": step " + step + " differs from 1 ms by " + worst);
        }
    }

    /** Report, and fail the process if any check failed. */
    public static function finish(label:String):Void {
        if (errors == 0) trace("All " + label + " real-time consistency tests passed!");
        else {
            trace(errors + " " + label + " real-time consistency tests failed");
            Sys.exit(1);
        }
    }
}
