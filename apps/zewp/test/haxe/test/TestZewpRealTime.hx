package test;

import zewp.ZewpSequencer;
import worldofcake.SeededRandomSource;

/** Zewp's agents move at real-time speeds (see core/test/haxe/test/RealTimeCheck.hx). */
class TestZewpRealTime {
    static function main():Void {
        RealTimeCheck.sameAtEveryStep("zewp", function() return new ZewpSequencer(new SeededRandomSource(7)), function(m) {
            var z:ZewpSequencer = cast m;
            return [for (a in z.getZewps()) for (v in [a.position.x, a.position.y]) v];
        }, 2.0);
        RealTimeCheck.finish("zewp");
    }
}
