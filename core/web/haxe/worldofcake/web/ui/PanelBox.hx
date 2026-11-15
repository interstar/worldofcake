package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.PanelPoint;

/** Decorative filled, optionally bordered rectangle behind a labelled container's controls. */
class PanelBox implements IWidget {
    var x:Float; var y:Float; var w:Float; var h:Float;
    var fill:Int; var fillAlpha:Float; var border:Int; var borderAlpha:Float;

    public function new(position:PanelPoint, size:PanelPoint, mapper:CoordinateMapper,
                        fill:Int, fillAlpha:Float, border:Int, borderAlpha:Float) {
        x = position.x; y = position.y; w = size.x; h = size.y;
        this.fill = fill; this.fillAlpha = fillAlpha; this.border = border; this.borderAlpha = borderAlpha;
    }

    public function draw(ctx:CanvasRenderingContext2D):Void {
        Paint.fillRoundRect(ctx, x + 0.5, y + 0.5, w - 1, h - 1, Paint.CORNER * 1.5, fill, fillAlpha, border, borderAlpha);
    }
}
