package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.PanelPoint;

/** Passive status text owned by an app view. */
class PanelStatus implements IWidget {
    var x:Float; var y:Float; var w:Float; var h:Float;
    var text:String = "";

    public function new(position:PanelPoint, size:PanelPoint, mapper:CoordinateMapper) {
        x = position.x; y = position.y; w = size.x; h = size.y;
    }

    public function setText(value:String):Void text = value == null ? "" : value;

    public function draw(ctx:CanvasRenderingContext2D):Void Paint.text(ctx, text, x + 2, y, w - 4, h, 0xB43B3B, 12, false, "left");
}
