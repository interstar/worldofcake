package test;

import gbloink.Gbloink;
import worldofcake.LocalPoint;
import worldofcake.SeededRandomSource;
import test.RealTimeCheck.check;

/** Gbloink's ball speeds are real-time speeds (see core/test/haxe/test/RealTimeCheck.hx). */
class TestGbloinkRealTime {
    static function main():Void {
        RealTimeCheck.sameAtEveryStep("gbloink", function() {
            var g = new Gbloink(new LocalPoint(700, 500), new SeededRandomSource(7));
            g.mouseDown(Gbloink.PLAY_AREA_UID, new LocalPoint(300, 260)); // a block to collide with
            return g;
        }, function(m) {
            var g:Gbloink = cast m;
            return [for (b in g.balls) for (v in [b.pos.x, b.pos.y]) v];
        }, 0.5);

        // Absolute speed: a ball at the default knob setting covers its speed in one second.
        var g = new Gbloink(new LocalPoint(700, 500), new SeededRandomSource(7));
        var ball = g.balls[0];
        var x0 = ball.pos.x, y0 = ball.pos.y;
        RealTimeCheck.run(g, 1.0, 1.0 / 60.0);
        var travelled = Math.sqrt(Math.pow(ball.pos.x - x0, 2) + Math.pow(ball.pos.y - y0, 2));
        check(Math.abs(travelled - Gbloink.DEFAULT_BALL_SPEED) < 1.0, "gbloink default ball travels its speed per second, got " + travelled);

        RealTimeCheck.finish("gbloink");
    }
}
