package test;

import tileland.TileLandSequencer;
import worldofcake.SeededRandomSource;

/** TileLand's cursors move at real-time speeds (see core/test/haxe/test/RealTimeCheck.hx). */
class TestTileLandRealTime {
    static function main():Void {
        RealTimeCheck.sameAtEveryStep("tileland", function() return new TileLandSequencer(new SeededRandomSource(7)), function(m) {
            var t:TileLandSequencer = cast m;
            return [for (c in t.getCursors()) for (v in [c.position.x, c.position.y]) v];
        }, 1e-6);
        RealTimeCheck.finish("tileland");
    }
}
