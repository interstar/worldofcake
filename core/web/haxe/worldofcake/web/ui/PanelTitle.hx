package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.PanelPoint;

/** The panel's title text. */
class PanelTitle implements IWidget {
    var x:Float; var y:Float; var w:Float; var h:Float;
    var text:String;

    public function new(position:PanelPoint, size:PanelPoint, mapper:CoordinateMapper, text:String) {
        x = position.x; y = position.y; w = size.x; h = size.y;
        this.text = text;
    }

    public function draw(ctx:CanvasRenderingContext2D):Void Paint.text(ctx, text, x, y, w - 5, h, 0x4A453C, 24, true, "left");
}
