package test;

import timeslider.TimeSliderSequencer;
import worldofcake.LocalPoint;
import generated.timeslider.TimeSliderControlIdsGenerated;
import test.RealTimeCheck.check;

/** TimeSlider's glides take real time (see core/test/haxe/test/RealTimeCheck.hx). */
class TestTimeSliderRealTime {
    static function main():Void {
        RealTimeCheck.sameAtEveryStep("timeslider", function() {
            var s = new TimeSliderSequencer(120, 0.5);
            s.mouseDown(TimeSliderControlIdsGenerated.LANE1TRACK, new LocalPoint(0.8, 0.8));
            return s;
        }, function(m) {
            var s:TimeSliderSequencer = cast m;
            return [for (t in s.getSliders()) t.value];
        }, 1e-6);

        // Absolute time: a glide takes its travel time in real seconds.
        var slider = new TimeSliderSequencer(120, 0.5);
        var track = slider.getSliders()[0];
        slider.mouseDown(TimeSliderControlIdsGenerated.LANE1TRACK, new LocalPoint(1.0, 0.9));
        var arrived = -1.0;
        var t = 0.0;
        while (t < 10 && arrived < 0) {
            slider.advanceTime(1.0 / 60.0);
            t += 1.0 / 60.0;
            if (!track.moving) arrived = t;
        }
        check(arrived > 0 && arrived <= 0.5 + 1.0 / 60.0 + 1e-9, "fastest TimeSlider glide arrives within its 0.5 s travel time, got " + arrived);

        RealTimeCheck.finish("timeslider");
    }
}
