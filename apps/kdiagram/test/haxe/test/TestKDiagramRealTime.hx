package test;

import kdiagram.KDiagramSequencer;
import worldofcake.SeededRandomSource;

/** K-Diagram's cursors move at real-time speeds (see core/test/haxe/test/RealTimeCheck.hx). */
class TestKDiagramRealTime {
    static function main():Void {
        RealTimeCheck.sameAtEveryStep("kdiagram", function() return new KDiagramSequencer(new SeededRandomSource(7)), function(m) {
            var k:KDiagramSequencer = cast m;
            return [for (i in 0...3) for (v in [k.getCursorPosX(i), k.getCursorPosY(i)]) v];
        }, 1e-6);
        RealTimeCheck.finish("kdiagram");
    }
}
