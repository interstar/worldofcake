package worldofcake.ui;

import openfl.display.Sprite;
import openfl.events.FocusEvent;
import openfl.events.KeyboardEvent;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;
import worldofcake.PanelPoint;
import worldofcake.curve.CurveEditorModel;
import worldofcake.curve.ICurveSource;

/**
    The OpenFL curve editor popup: draws a `CurveEditorModel` and passes it mouse events (in
    panel coordinates). Its owner (a `CurveButton`) adds it to the view and routes presses to it.
**/
class CurveEditor extends Sprite {
    public static inline var ERROR_COLOUR:Int = 0xC0392B;
    static inline var GRAPH_BACKGROUND:Int = 0x13161C;
    static inline var GRID:Int = 0x2A2F38;
    static inline var CURVE_SAMPLES:Int = 160;

    var model:CurveEditorModel;
    var colour:Int;
    var owner:IComponent;
    /** Panel length to window length. */
    var k:Float;
    var titleField:TextField;
    var presetFields:Array<TextField> = [];
    var formula:TextField;
    var messageField:TextField;

    public function new(model:CurveEditorModel, colour:Int, owner:IComponent) {
        super();
        this.model = model;
        this.colour = colour;
        this.owner = owner;
        k = owner.panelLengthToWindowLength(1);
        var at = owner.panelToWindow(new PanelPoint(model.bounds.x, model.bounds.y));
        x = at.x;
        y = at.y;

        titleField = label(model.titleRect, model.title, 13, Chrome.TEXT, true, "left");
        for (i in 0...model.presetRects.length) {
            presetFields.push(label(model.presetRects[i], CurveEditorModel.PRESETS[i].name, 12, Chrome.TEXT, false, "center"));
        }
        messageField = label(model.messageRect, CurveEditorModel.HINT, 11, Chrome.BORDER_ACTIVE, false, "left");

        var r = model.fieldRect;
        formula = new TextField();
        formula.type = TextFieldType.INPUT;
        formula.defaultTextFormat = new TextFormat("_typewriter", 13, Chrome.TEXT, false);
        formula.x = lx(r.x) + 6;
        formula.y = ly(r.y) + Math.max(0, (r.height * k - 18) * 0.5);
        formula.width = Math.max(1, r.width * k - 12);
        formula.height = Math.min(r.height * k, 20);
        formula.text = model.state.draft;
        formula.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
        formula.addEventListener(FocusEvent.FOCUS_OUT, onFocusOut);
        addChild(formula);
        redraw();
    }

    function lx(px:Float):Float return (px - model.bounds.x) * k;
    function ly(py:Float):Float return (py - model.bounds.y) * k;

    function label(r:EditorRect, text:String, size:Int, textColour:Int, bold:Bool, align:String):TextField {
        var field = new TextField();
        field.defaultTextFormat = new TextFormat("_sans", size, textColour, bold, null, null, null, null, align);
        field.selectable = false;
        field.mouseEnabled = false;
        field.text = text;
        field.x = lx(r.x);
        field.y = ly(r.y) + Math.max(0, (r.height * k - size - 6) * 0.5);
        field.width = r.width * k;
        field.height = r.height * k;
        addChild(field);
        return field;
    }

    function focused():Bool return stage != null && stage.focus == formula;

    /** The model's curve state changed (or time passed: the input marker moves). */
    public function update(state:CurveState):Void {
        model.setState(state);
        if (!focused() && formula.text != state.draft) formula.text = state.draft;
        redraw();
    }

    function submitFormula():Void model.submitText(formula.text);

    function onKeyDown(event:KeyboardEvent):Void {
        if (event.keyCode == 13) submitFormula();
    }

    function onFocusOut(_):Void submitFormula();

    public function dispose():Void {
        formula.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
        formula.removeEventListener(FocusEvent.FOCUS_OUT, onFocusOut);
        if (focused()) {
            submitFormula();
            stage.focus = null;
        }
    }

    /** A press (panel coordinates). False when it closes the editor. */
    public function mouseDown(p:PanelPoint):Bool {
        if (model.inField(p.x, p.y)) {
            if (stage != null) stage.focus = formula;
            return true;
        }
        if (focused()) {
            submitFormula();
            stage.focus = null;
        }
        var stillOpen = model.mouseDown(p.x, p.y);
        if (stillOpen) redraw();
        return stillOpen;
    }

    public function mouseDrag(p:PanelPoint):Void {
        model.mouseDrag(p.x, p.y);
        redraw();
    }

    public function mouseUp(p:PanelPoint):Void {
        model.mouseUp(p.x, p.y);
        redraw();
    }

    function rect(r:EditorRect, fill:Int, border:Int, corner:Float):Void {
        var g = graphics;
        g.lineStyle(1, border);
        g.beginFill(fill);
        g.drawRoundRect(lx(r.x) + 0.5, ly(r.y) + 0.5, r.width * k - 1, r.height * k - 1, corner, corner);
        g.endFill();
        g.lineStyle();
    }

    function redraw():Void {
        var g = graphics;
        g.clear();
        // Shadow and face.
        var b = model.bounds;
        g.beginFill(0x000000, 0.18);
        g.drawRoundRect(3, 4, b.width * k, b.height * k, Chrome.CORNER * 1.5, Chrome.CORNER * 1.5);
        g.endFill();
        rect(b, Chrome.FACE, Chrome.BORDER_ACTIVE, Chrome.CORNER * 1.5);
        var c = model.closeRect;
        g.lineStyle(1.6, Chrome.TEXT);
        g.moveTo(lx(c.x) + 5, ly(c.y) + 5);
        g.lineTo(lx(c.x + c.width) - 5, ly(c.y + c.height) - 5);
        g.moveTo(lx(c.x + c.width) - 5, ly(c.y) + 5);
        g.lineTo(lx(c.x) + 5, ly(c.y + c.height) - 5);
        g.lineStyle();

        for (i in 0...model.presetRects.length) {
            var pressed = model.pressedPresetIndex() == i;
            var current = model.state.text == CurveEditorModel.PRESETS[i].text;
            rect(model.presetRects[i], pressed ? Chrome.FACE_PRESSED : (current ? Chrome.FACE_ACTIVE : Chrome.FACE),
                current ? Chrome.BORDER_ACTIVE : Chrome.BORDER, Chrome.CORNER);
        }
        rect(model.fieldRect, Chrome.FACE, model.hasError() ? ERROR_COLOUR : Chrome.BORDER, Chrome.CORNER);
        messageField.textColor = model.hasError() ? ERROR_COLOUR : Chrome.BORDER_ACTIVE;
        messageField.text = model.message();

        drawGraph();
    }

    function drawGraph():Void {
        var g = graphics;
        var r = model.graphRect;
        var left = lx(r.x), top = ly(r.y), w = r.width * k, h = r.height * k;
        g.beginFill(GRAPH_BACKGROUND);
        g.drawRoundRect(left, top, w, h, Chrome.CORNER, Chrome.CORNER);
        g.endFill();
        g.lineStyle(1, GRID);
        for (i in 1...4) {
            g.moveTo(left + w * i / 4, top);
            g.lineTo(left + w * i / 4, top + h);
            g.moveTo(left, top + h * i / 4);
            g.lineTo(left + w, top + h * i / 4);
        }
        g.moveTo(left, top + h);
        g.lineTo(left + w, top);

        var curve = model.curve();
        var ys = curve.sample(CURVE_SAMPLES);
        g.lineStyle(2, colour);
        for (i in 0...ys.length) {
            var px = left + w * i / (ys.length - 1);
            var py = top + h * (1 - ys[i]);
            if (i == 0) g.moveTo(px, py) else g.lineTo(px, py);
        }
        g.lineStyle();

        // Where the input is now, and what comes out.
        var input = model.state.input;
        if (Math.isFinite(input)) {
            var px = left + w * input;
            var py = top + h * (1 - curve.map(input));
            g.lineStyle(1, 0xFFFFFF, 0.35);
            g.moveTo(px, top + h);
            g.lineTo(px, py);
            g.lineTo(left, py);
            g.lineStyle();
            g.beginFill(0xFFFFFF);
            g.drawCircle(px, py, 3);
            g.endFill();
        }

        var points = model.handles();
        if (points != null) {
            for (i in 0...points.length) {
                var px = left + w * points[i].x;
                var py = top + h * (1 - points[i].y);
                var active = i == model.activeHandle();
                var gone = active && model.removing;
                g.lineStyle(1.5, gone ? ERROR_COLOUR : colour);
                g.beginFill(active && !gone ? colour : GRAPH_BACKGROUND);
                g.drawCircle(px, py, active ? 5 : 4);
                g.endFill();
            }
            g.lineStyle();
        }
    }
}
