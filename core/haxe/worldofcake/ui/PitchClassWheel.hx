package worldofcake.ui;

import openfl.display.Graphics;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencer;
import worldofcake.PanelPoint;
import worldofcake.PitchClassProfile;
import worldofcake.ui.PitchClassWheelLook as Look;

/**
    Which pitch classes a voice has been playing (a `PitchClassProfile`), as a
    wheel of 12 segments with the last note's name in the middle. See
    `PitchClassWheelLook`. Reads its source from the live model on `refresh()`.
**/
class PitchClassWheel extends Sprite implements IDisplayWidget {
    var displayIndex:Int;
    var sequencer:ISequencer;
    var colour:Int;
    var w:Float;
    var h:Float;
    var labels:Array<TextField> = [];
    var labelColours:Array<Int> = [];
    var noteName:TextField;
    var shown:String = null;

    public function new(displayIndex:Int, position:PanelPoint, size:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencer, colour:Int, label:String) {
        super();
        mouseEnabled = false;
        mouseChildren = false;
        this.displayIndex = displayIndex;
        this.sequencer = sequencer;
        this.colour = colour;
        var windowPosition = mapper.backward(position.x, position.y);
        var windowSize = mapper.backward(size.x, size.y);
        x = windowPosition.x;
        y = windowPosition.y;
        w = windowSize.x;
        h = windowSize.y;
        var r1 = Look.radius(w, h), r0 = r1 * Look.INNER, mid = (r0 + r1) * 0.5;
        for (pc in 0...12) {
            var a = Look.midAngle(pc);
            var field = textField(Math.max(6.0, r1 * 0.17), false);
            field.text = PitchClassProfile.NAMES[pc];
            field.x = w * 0.5 + mid * Math.cos(a) - field.width * 0.5;
            field.y = h * 0.5 + mid * Math.sin(a) - field.height * 0.5;
            labels.push(field);
            labelColours.push(-1);
            addChild(field);
        }
        noteName = textField(r0 * 0.8, true);
        addChild(noteName);
        refresh();
    }

    public function refresh():Void {
        var data:PitchClassData = null;
        var sources = sequencer == null ? null : sequencer.getDisplaySources();
        if (sources != null && displayIndex >= 0 && displayIndex < sources.length) {
            data = sources[displayIndex].data(sequencer.getLogicalTime());
        }
        // Redraw only when what is shown changes (weights in 1% steps, name opacity in 5% steps).
        var key = data == null ? "" : data.last + ":" + Math.round(Look.nameAlpha(data.age) * 20) + ":"
            + [for (v in data.weights) Math.round(v * 100)].join(",");
        if (key == shown) return;
        shown = key;
        draw(data);
    }

    function draw(data:PitchClassData):Void {
        var g = graphics;
        g.clear();
        var cx = w * 0.5, cy = h * 0.5;
        var r1 = Look.radius(w, h), r0 = r1 * Look.INNER;
        var last = data == null ? -1 : data.last;
        for (pc in 0...12) {
            var weight = data == null ? 0.0 : data.weights[pc];
            var a0 = Look.startAngle(pc), a1 = Look.endAngle(pc);
            g.lineStyle(0.75, Look.EDGE);
            g.beginFill(Look.isSharp(pc) ? Look.SHARP_BASE : Look.NATURAL_BASE);
            segment(g, cx, cy, r0, r1, a0, a1);
            g.endFill();
            var alpha = Look.fillAlpha(weight);
            if (alpha > 0) {
                g.lineStyle();
                g.beginFill(colour, alpha);
                segment(g, cx, cy, r0, r1, a0, a1);
                g.endFill();
            }
            var labelColour = Look.labelOnColour(weight) ? Look.LABEL_ON_COLOUR : Look.LABEL;
            if (labelColours[pc] != labelColour) {
                labelColours[pc] = labelColour;
                labels[pc].textColor = labelColour;
            }
        }
        if (last >= 0) {
            var pc = last % 12;
            g.lineStyle(2.5, Look.darker(colour));
            segment(g, cx, cy, r0, r1, Look.startAngle(pc), Look.endAngle(pc));
            g.lineStyle();
            noteName.text = PitchClassProfile.pitchClassName(last);
            noteName.textColor = Look.darker(colour);
            noteName.alpha = Look.nameAlpha(data.age);
        } else {
            noteName.text = "–";
            noteName.textColor = Look.EDGE;
            noteName.alpha = 1.0;
        }
        noteName.x = cx - noteName.width * 0.5;
        noteName.y = cy - noteName.height * 0.5;
    }

    function textField(size:Float, bold:Bool):TextField {
        var field = new TextField();
        field.defaultTextFormat = new TextFormat("_sans", Std.int(Math.max(6, Math.round(size))), Look.LABEL, bold);
        field.selectable = false;
        field.mouseEnabled = false;
        field.autoSize = TextFieldAutoSize.CENTER;
        return field;
    }

    /** A ring segment from angle a0 to a1 (radians), as a closed polygon. */
    static function segment(g:Graphics, cx:Float, cy:Float, r0:Float, r1:Float, a0:Float, a1:Float):Void {
        var steps = 8;
        g.moveTo(cx + r1 * Math.cos(a0), cy + r1 * Math.sin(a0));
        for (i in 1...steps + 1) {
            var a = a0 + (a1 - a0) * i / steps;
            g.lineTo(cx + r1 * Math.cos(a), cy + r1 * Math.sin(a));
        }
        for (i in 0...steps + 1) {
            var a = a1 - (a1 - a0) * i / steps;
            g.lineTo(cx + r0 * Math.cos(a), cy + r0 * Math.sin(a));
        }
        g.lineTo(cx + r1 * Math.cos(a0), cy + r1 * Math.sin(a0));
    }
}
