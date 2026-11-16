package test;

import test.RealTimeCheck.check;

/**
    SequencerCore's clock: a second of host time is a second of model time at every host step size.
    Each app checks its own model's speeds: apps/<app>/test/test-<app>-realtime.hxml.
**/
class TestRealTime {
    static function main():Void {
        RealTimeCheck.sameAtEveryStep("core", function() return new QuietSequencer(), function(m) return [m.getLogicalTime()], 1e-9);
        var paused = new QuietSequencer();
        paused.setPaused(true);
        RealTimeCheck.run(paused, 1.0, 1.0 / 60.0);
        check(paused.getLogicalTime() == 0, "a paused model's clock does not move");
        RealTimeCheck.finish("core");
    }
}
