package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.WindowPoint;

/** Rotary knob (as `worldofcake.ui.Knob`): click sets from the vertical position, drag up/down to adjust. */
class Knob extends WidgetBase implements IValueWidget {
    public static inline var SWEEP_START:Float = 135;
    public static inline var SWEEP:Float = 270;
    static inline var LABEL_HEIGHT:Float = 16;

    public var valueSource:Int->Null<Float>;
    var label:String;
    var showLabel:Bool;
    var colour:Int;
    var min:Float;
    var max:Float;
    var value:Float;
    var mapping:String;
    var dragging:Bool = false;
    var dragStartY:Float = 0;
    var dragStartValue:Float = 0;

    public function new(uid:Int, panelPos:PanelPoint, panelSize:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencerControl, min:Float, max:Float, defaultValue:Float, label:String, colour:Int,
                        mapping:String = "linear", showLabel:Bool = true) {
        super(uid, panelPos, panelSize, mapper, new LocalPoint(0, 0), new LocalPoint(panelSize.x, panelSize.y), sequencer);
        this.min = min;
        this.max = max;
        this.mapping = mapping;
        this.label = label;
        this.showLabel = showLabel;
        this.colour = colour;
        value = clamp(defaultValue);
    }

    public function setValue(v:Float):Void value = clamp(v);
    public function getValue():Float return value;

    override public function handleMouseDown(point:WindowPoint):Bool {
        if (!common.inBounds(point)) return false;
        dragging = true;
        dragStartY = point.y;
        dragStartValue = value;
        var local = windowToLocal(point);
        value = normalizedToValue(Math.max(0.0, Math.min(1.0, 1.0 - local.y / Math.max(1.0, height))));
        common.sequencer.newValue(getUID(), value);
        return true;
    }

    override public function handleMouseDragged(point:WindowPoint):Bool {
        var normalized = valueToNormalized(dragStartValue) + (dragStartY - point.y) / Math.max(1.0, height);
        value = normalizedToValue(Math.max(0.0, Math.min(1.0, normalized)));
        common.sequencer.newValue(getUID(), value);
        return true;
    }

    override public function handleMouseUp(point:WindowPoint):Bool {
        dragging = false;
        return true;
    }

    function clamp(v:Float):Float return Math.max(min, Math.min(max, v));

    function logarithmic():Bool return mapping == "logarithmic" && min > 0.0 && max > min;

    function valueToNormalized(v:Float):Float {
        var c = clamp(v);
        return logarithmic() ? Math.log(c / min) / Math.log(max / min) : (c - min) / (max - min);
    }

    function normalizedToValue(n:Float):Float {
        return logarithmic() ? min * Math.pow(max / min, n) : min + n * (max - min);
    }

    override public function draw(ctx:CanvasRenderingContext2D):Void {
        if (!dragging && valueSource != null) {
            var v = valueSource(getUID());
            if (v != null) value = clamp(v);
        }
        var labelSpace = showLabel ? LABEL_HEIGHT : 0;
        var diameter = Math.max(4, Math.min(width, height - labelSpace) - 4);
        var cx = left + width * 0.5;
        var cy = top + (height - labelSpace) * 0.5;
        var thickness = Math.max(2, diameter * 0.09);
        var radius = (diameter - thickness) * 0.5;
        var a0 = SWEEP_START * Math.PI / 180;
        ctx.lineCap = "round";
        ctx.lineWidth = thickness;
        ctx.strokeStyle = Paint.css(Paint.TRACK);
        ctx.beginPath();
        ctx.arc(cx, cy, radius, a0, (SWEEP_START + SWEEP) * Math.PI / 180);
        ctx.stroke();
        ctx.strokeStyle = Paint.css(colour);
        ctx.beginPath();
        ctx.arc(cx, cy, radius, a0, (SWEEP_START + valueToNormalized(value) * SWEEP) * Math.PI / 180);
        ctx.stroke();
        ctx.lineCap = "butt";
        Paint.circle(ctx, cx, cy, radius * 0.55);
        ctx.fillStyle = Paint.css(Paint.FACE);
        ctx.fill();
        ctx.lineWidth = 1;
        ctx.strokeStyle = Paint.css(Paint.BORDER);
        ctx.stroke();
        if (showLabel) Paint.text(ctx, label, left, top + height - LABEL_HEIGHT, width, LABEL_HEIGHT, Paint.TEXT, 11);
    }
}
