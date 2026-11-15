package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencer;
import worldofcake.PanelPoint;
import worldofcake.PitchClassProfile;
import worldofcake.ui.PitchClassWheelLook as Look;

/**
    Which pitch classes a voice has been playing (a `PitchClassProfile`), as a
    wheel of 12 segments with the last note's name in the middle. See
    `PitchClassWheelLook`. Same constructor as the OpenFL `worldofcake.ui.PitchClassWheel`.
**/
class PitchClassWheel implements IDisplayWidget {
    public var displayIndex(default, null):Int;
    var x:Float; var y:Float; var w:Float; var h:Float;
    var colour:Int;
    var label:String;
    var data:PitchClassData;

    public function new(displayIndex:Int, position:PanelPoint, size:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencer, colour:Int, label:String) {
        this.displayIndex = displayIndex;
        x = position.x; y = position.y; w = size.x; h = size.y;
        this.colour = colour;
        this.label = label;
    }

    public function show(value:Dynamic):Void data = value;

    public function draw(ctx:CanvasRenderingContext2D):Void {
        var cx = x + w * 0.5, cy = y + h * 0.5;
        var r1 = Look.radius(w, h), r0 = r1 * Look.INNER;
        var weights = data == null ? null : data.weights;
        var last = data == null ? -1 : data.last;
        var labelSize = Math.max(6.0, r1 * 0.17);
        ctx.save();
        for (pc in 0...12) {
            var a0 = Look.startAngle(pc), a1 = Look.endAngle(pc);
            segment(ctx, cx, cy, r0, r1, a0, a1);
            ctx.fillStyle = Paint.css(Look.isSharp(pc) ? Look.SHARP_BASE : Look.NATURAL_BASE);
            ctx.fill();
            var weight = weights == null ? 0.0 : weights[pc];
            var alpha = Look.fillAlpha(weight);
            if (alpha > 0) {
                ctx.fillStyle = Paint.css(colour, alpha);
                ctx.fill();
            }
            ctx.lineWidth = 0.75;
            ctx.strokeStyle = Paint.css(Look.EDGE);
            ctx.stroke();
        }
        if (last >= 0) {
            var pc = last % 12;
            segment(ctx, cx, cy, r0, r1, Look.startAngle(pc), Look.endAngle(pc));
            ctx.lineWidth = 2.5;
            ctx.strokeStyle = Paint.css(Look.darker(colour));
            ctx.stroke();
        }
        ctx.font = labelSize + "px " + Paint.FONT;
        ctx.textAlign = "center";
        ctx.textBaseline = "middle";
        var mid = (r0 + r1) * 0.5;
        for (pc in 0...12) {
            var a = Look.midAngle(pc);
            var weight = weights == null ? 0.0 : weights[pc];
            ctx.fillStyle = Paint.css(Look.labelOnColour(weight) ? Look.LABEL_ON_COLOUR : Look.LABEL);
            ctx.fillText(PitchClassProfile.NAMES[pc], cx + mid * Math.cos(a), cy + mid * Math.sin(a));
        }
        ctx.font = "bold " + (r0 * 0.8) + "px " + Paint.FONT;
        if (last >= 0) {
            ctx.fillStyle = Paint.css(Look.darker(colour), Look.nameAlpha(data.age));
            ctx.fillText(PitchClassProfile.pitchClassName(last), cx, cy);
        } else {
            ctx.fillStyle = Paint.css(Look.EDGE);
            ctx.fillText("–", cx, cy);
        }
        ctx.restore();
    }

    static function segment(ctx:CanvasRenderingContext2D, cx:Float, cy:Float, r0:Float, r1:Float, a0:Float, a1:Float):Void {
        ctx.beginPath();
        ctx.arc(cx, cy, r1, a0, a1, false);
        ctx.arc(cx, cy, r0, a1, a0, true);
        ctx.closePath();
    }
}
