package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.PanelPoint;

/** A short piece of static text centred in its cell (e.g. a column heading). */
class PanelText implements IWidget {
    var x:Float; var y:Float; var w:Float; var h:Float;
    var text:String; var colour:Int;

    public function new(position:PanelPoint, size:PanelPoint, mapper:CoordinateMapper, text:String, colour:Int) {
        x = position.x; y = position.y; w = size.x; h = size.y;
        this.text = text; this.colour = colour;
    }

    public function draw(ctx:CanvasRenderingContext2D):Void Paint.text(ctx, text, x, y, w, h, colour, 12);
}
