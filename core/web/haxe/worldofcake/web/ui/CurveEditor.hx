package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.curve.CurveEditorModel;

/**
    The web curve editor popup (as `worldofcake.ui.CurveEditor`): draws a `CurveEditorModel` on
    the canvas. Its `CurveButton` routes input to the model; the formula is edited with the
    panel's text field (`formula`).
**/
class CurveEditor implements IWidget {
    public static inline var ERROR_COLOUR:Int = 0xC0392B;
    static inline var GRAPH_BACKGROUND:Int = 0x13161C;
    static inline var GRID:Int = 0x2A2F38;
    static inline var CURVE_SAMPLES:Int = 160;

    public var model(default, null):CurveEditorModel;
    public var formula(default, null):FormulaField;
    var colour:Int;

    public function new(model:CurveEditorModel, colour:Int) {
        this.model = model;
        this.colour = colour;
        formula = new FormulaField(model);
    }

    public function draw(ctx:CanvasRenderingContext2D):Void {
        var b = model.bounds;
        ctx.save();
        Paint.fillRoundRect(ctx, b.x + 3, b.y + 4, b.width, b.height, Paint.CORNER * 1.5, 0x000000, 0.18);
        Paint.fillRoundRect(ctx, b.x + 0.5, b.y + 0.5, b.width - 1, b.height - 1, Paint.CORNER * 1.5, Paint.FACE, 1, Paint.BORDER_ACTIVE);
        var t = model.titleRect;
        Paint.text(ctx, model.title, t.x, t.y, t.width, t.height, Paint.TEXT, 13, true, "left");
        var c = model.closeRect;
        ctx.lineWidth = 1.6;
        ctx.strokeStyle = Paint.css(Paint.TEXT);
        ctx.beginPath();
        ctx.moveTo(c.x + 5, c.y + 5);
        ctx.lineTo(c.x + c.width - 5, c.y + c.height - 5);
        ctx.moveTo(c.x + c.width - 5, c.y + 5);
        ctx.lineTo(c.x + 5, c.y + c.height - 5);
        ctx.stroke();

        for (i in 0...model.presetRects.length) {
            var r = model.presetRects[i];
            var current = model.state.text == CurveEditorModel.PRESETS[i].text;
            Paint.face(ctx, r.x, r.y, r.width, r.height, current, model.pressedPresetIndex() == i);
            Paint.text(ctx, CurveEditorModel.PRESETS[i].name, r.x, r.y, r.width, r.height, Paint.TEXT, 12);
        }

        var f = model.fieldRect;
        Paint.fillRoundRect(ctx, f.x + 0.5, f.y + 0.5, f.width - 1, f.height - 1, Paint.CORNER, Paint.FACE, 1,
            model.hasError() ? ERROR_COLOUR : Paint.BORDER);
        if (!formula.editing) {
            ctx.save();
            ctx.beginPath();
            ctx.rect(f.x + 6, f.y, f.width - 12, f.height);
            ctx.clip();
            ctx.font = "13px monospace";
            ctx.fillStyle = Paint.css(Paint.TEXT);
            ctx.textBaseline = "middle";
            ctx.textAlign = "left";
            ctx.fillText(model.state.draft, f.x + 6, f.y + f.height * 0.5);
            ctx.restore();
        }
        var m = model.messageRect;
        Paint.text(ctx, model.message(), m.x, m.y, m.width, m.height, model.hasError() ? ERROR_COLOUR : Paint.BORDER_ACTIVE, 11, false, "left");

        drawGraph(ctx);
        ctx.restore();
    }

    function drawGraph(ctx:CanvasRenderingContext2D):Void {
        var r = model.graphRect;
        var left = r.x, top = r.y, w = r.width, h = r.height;
        Paint.fillRoundRect(ctx, left, top, w, h, Paint.CORNER, GRAPH_BACKGROUND);
        ctx.lineWidth = 1;
        ctx.strokeStyle = Paint.css(GRID);
        ctx.beginPath();
        for (i in 1...4) {
            ctx.moveTo(left + w * i / 4, top);
            ctx.lineTo(left + w * i / 4, top + h);
            ctx.moveTo(left, top + h * i / 4);
            ctx.lineTo(left + w, top + h * i / 4);
        }
        ctx.moveTo(left, top + h);
        ctx.lineTo(left + w, top);
        ctx.stroke();

        var curve = model.curve();
        var ys = curve.sample(CURVE_SAMPLES);
        ctx.lineWidth = 2;
        ctx.strokeStyle = Paint.css(colour);
        ctx.beginPath();
        for (i in 0...ys.length) {
            var px = left + w * i / (ys.length - 1);
            var py = top + h * (1 - ys[i]);
            if (i == 0) ctx.moveTo(px, py) else ctx.lineTo(px, py);
        }
        ctx.stroke();

        // Where the input is now, and what comes out.
        var input = model.state.input;
        if (Math.isFinite(input)) {
            var px = left + w * input;
            var py = top + h * (1 - curve.map(input));
            ctx.lineWidth = 1;
            ctx.strokeStyle = Paint.css(0xFFFFFF, 0.35);
            ctx.beginPath();
            ctx.moveTo(px, top + h);
            ctx.lineTo(px, py);
            ctx.lineTo(left, py);
            ctx.stroke();
            ctx.fillStyle = Paint.css(0xFFFFFF);
            Paint.circle(ctx, px, py, 3);
            ctx.fill();
        }

        var points = model.handles();
        if (points != null) {
            for (i in 0...points.length) {
                var active = i == model.activeHandle();
                var gone = active && model.removing;
                Paint.circle(ctx, left + w * points[i].x, top + h * (1 - points[i].y), active ? 5 : 4);
                ctx.fillStyle = Paint.css(active && !gone ? colour : GRAPH_BACKGROUND);
                ctx.fill();
                ctx.lineWidth = 1.5;
                ctx.strokeStyle = Paint.css(gone ? ERROR_COLOUR : colour);
                ctx.stroke();
            }
        }
    }
}

/** The editor's formula, edited with the panel's text field. */
class FormulaField implements ITextEditable {
    public var editing:Bool = false;
    var model:CurveEditorModel;

    public function new(model:CurveEditorModel) this.model = model;

    public function fieldRect():{x:Float, y:Float, width:Float, height:Float} return model.fieldRect;
    public function getText():String return model.state.draft;
    public function submit(value:String):Void model.submitText(value);
    public function monospace():Bool return true;
}
