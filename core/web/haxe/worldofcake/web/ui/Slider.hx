package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.WindowPoint;

/** Linear slider (as `worldofcake.ui.Slider`): click or drag sets the value from the position. */
class Slider extends WidgetBase implements IValueWidget {
    public var valueSource:Int->Null<Float>;
    var min:Float;
    var max:Float;
    var value:Float;
    var vertical:Bool;
    var colour:Int;
    var dragging:Bool = false;

    public function new(uid:Int, panelPos:PanelPoint, panelSize:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencerControl, min:Float, max:Float, defaultValue:Float,
                        vertical:Bool, colour:Int) {
        super(uid, panelPos, panelSize, mapper, new LocalPoint(0, 0), new LocalPoint(panelSize.x, panelSize.y), sequencer);
        this.min = min;
        this.max = max;
        this.vertical = vertical;
        this.colour = colour;
        value = defaultValue;
    }

    public function setValue(v:Float):Void value = Math.max(min, Math.min(max, v));

    function fromPoint(point:WindowPoint):Void {
        var local = windowToLocal(point);
        var n = vertical ? 1 - local.y / height : local.x / width;
        value = min + Math.max(0, Math.min(1, n)) * (max - min);
        common.sequencer.newValue(getUID(), value);
    }

    override public function handleMouseDown(point:WindowPoint):Bool {
        if (!common.inBounds(point)) return false;
        dragging = true;
        fromPoint(point);
        return true;
    }

    override public function handleMouseDragged(point:WindowPoint):Bool {
        fromPoint(point);
        return true;
    }

    override public function handleMouseUp(point:WindowPoint):Bool {
        dragging = false;
        return true;
    }

    override public function draw(ctx:CanvasRenderingContext2D):Void {
        if (!dragging && valueSource != null) {
            var v = valueSource(getUID());
            if (v != null) setValue(v);
        }
        var n = max > min ? (value - min) / (max - min) : 0;
        Paint.fillRoundRect(ctx, left + 0.5, top + 0.5, width - 1, height - 1, Paint.CORNER, Paint.FACE, 1, Paint.BORDER);
        ctx.fillStyle = Paint.css(colour);
        if (vertical) ctx.fillRect(left + 2, top + 2 + (height - 4) * (1 - n), width - 4, (height - 4) * n);
        else ctx.fillRect(left + 2, top + 2, (width - 4) * n, height - 4);
    }
}
