package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.WindowPoint;

/**
    Exclusive choice (as `worldofcake.ui.SemanticSelect`). "compact": click the left or
    right half to step, or drag vertically to scroll; otherwise one segment per choice.
    Views keep the selection in step with the model (`setSelectedIndex`).
**/
class SemanticSelect extends WidgetBase {
    static inline var DRAG_PIXELS_PER_STEP:Float = 6;

    var labels:Array<String>;
    var values:Array<Float>;
    var colours:Array<Int>;
    var presentation:String;
    var selectedIndex:Int;
    var pressed:Bool = false;
    var dragging:Bool = false;
    var pressX:Float = 0;
    var pressY:Float = 0;
    var pressIndex:Int = 0;

    public function new(uid:Int, pos:PanelPoint, size:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencerControl, labels:Array<String>, values:Array<Float>,
                        colours:Array<Int>, defaultIndex:Int, presentation:String) {
        super(uid, pos, size, mapper, new LocalPoint(0, 0), new LocalPoint(size.x, size.y), sequencer);
        if (labels.length == 0 || labels.length != values.length || labels.length != colours.length)
            throw "SemanticSelect choice arrays must be non-empty and equal in length";
        this.labels = labels;
        this.values = values;
        this.colours = colours;
        this.presentation = presentation;
        selectedIndex = clampIndex(defaultIndex);
    }

    public function setSelectedIndex(index:Int):Void selectedIndex = clampIndex(index);
    public function getSelectedIndex():Int return selectedIndex;

    override public function handleMouseDown(point:WindowPoint):Bool {
        if (!common.inBounds(point)) return false;
        var local = windowToLocal(point);
        if (presentation == "compact") {
            pressed = true;
            dragging = false;
            pressX = local.x;
            pressY = point.y;
            pressIndex = selectedIndex;
        } else {
            choose(Std.int(Math.floor(local.x / (width / labels.length))));
        }
        return true;
    }

    override public function handleMouseDragged(point:WindowPoint):Bool {
        if (!pressed) return false;
        var rise = pressY - point.y;
        if (!dragging && Math.abs(rise) < DRAG_PIXELS_PER_STEP) return true;
        dragging = true;
        var steps = Std.int(rise / DRAG_PIXELS_PER_STEP);
        choose(Std.int(Math.max(0, Math.min(labels.length - 1, pressIndex + steps))));
        return true;
    }

    override public function handleMouseUp(point:WindowPoint):Bool {
        if (pressed && !dragging) choose(selectedIndex + (pressX < width * 0.5 ? -1 : 1));
        pressed = false;
        dragging = false;
        return true;
    }

    function choose(index:Int):Void {
        var next = clampIndex(index);
        if (next == selectedIndex) return;
        selectedIndex = next;
        common.sequencer.newValue(getUID(), values[selectedIndex]);
    }

    function clampIndex(index:Int):Int {
        var n = labels.length;
        return presentation == "compact" ? ((index % n) + n) % n : Std.int(Math.max(0, Math.min(n - 1, index)));
    }

    override public function draw(ctx:CanvasRenderingContext2D):Void {
        if (presentation == "compact") drawCompact(ctx) else drawSegmented(ctx);
    }

    function drawSegmented(ctx:CanvasRenderingContext2D):Void {
        var itemWidth = width / labels.length;
        for (i in 0...labels.length) {
            var selected = i == selectedIndex;
            var x = left + i * itemWidth;
            Paint.fillRoundRect(ctx, x + 1, top + 0.5, itemWidth - 2, height - 1, Paint.CORNER,
                colours[i], selected ? 1.0 : 0.16, colours[i], selected ? 1.0 : 0.55);
            Paint.text(ctx, labels[i], x, top, itemWidth, height, selected ? 0xFFFFFF : Paint.TEXT, 12, selected);
        }
    }

    function drawCompact(ctx:CanvasRenderingContext2D):Void {
        Paint.face(ctx, left, top, width, height, false, false);
        var chevron = Math.min(height * 0.18, 5);
        var margin = Math.min(height * 0.7, 18);
        chevronAt(ctx, left + margin * 0.6, top + height * 0.5, -chevron);
        chevronAt(ctx, left + width - margin * 0.6, top + height * 0.5, chevron);
        Paint.text(ctx, labels[selectedIndex], left + margin, top, width - 2 * margin, height, Paint.TEXT, 12);
    }

    function chevronAt(ctx:CanvasRenderingContext2D, cx:Float, cy:Float, half:Float):Void {
        ctx.lineWidth = 1.6;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        ctx.strokeStyle = Paint.css(Paint.TEXT);
        ctx.beginPath();
        ctx.moveTo(cx - half * 0.5, cy - Math.abs(half));
        ctx.lineTo(cx + half * 0.5, cy);
        ctx.lineTo(cx - half * 0.5, cy + Math.abs(half));
        ctx.stroke();
        ctx.lineCap = "butt";
    }
}
