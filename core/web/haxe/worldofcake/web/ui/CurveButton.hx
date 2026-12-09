package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.PopupLayout;
import worldofcake.WindowPoint;
import worldofcake.curve.Curve;
import worldofcake.curve.CurveEditorModel;
import worldofcake.curve.ICurveSource;
import worldofcake.ui.IOverlayOwner;

/**
    A button showing a small picture of a curve (as `worldofcake.ui.CurveButton`); a click opens
    a `CurveEditor` over the panel. Reads the curve through `ICurveSource.curveState(uid)` and
    changes it with `textSubmitted(uid, text)`.
**/
class CurveButton extends WidgetBase implements IOverlayOwner {
    static inline var THUMB_SAMPLES:Int = 32;

    public var view:WebPanelView;
    var label:String;
    var colour:Int;
    var panelSize:PanelPoint;
    /** The editor's layout: the pop-up page this button `:opens` (docs/POPUPS.md). */
    var popup:PopupLayout;
    var shownText:String;
    var thumbnail:Curve;
    var state:CurveState;
    var editor:CurveEditor;

    public function new(uid:Int, panelPos:PanelPoint, size:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencerControl, label:String, colour:Int, panelSize:PanelPoint, popup:PopupLayout) {
        super(uid, panelPos, size, mapper, new LocalPoint(0, 0), new LocalPoint(size.x, size.y), sequencer);
        this.label = label;
        this.colour = colour;
        this.panelSize = panelSize;
        this.popup = popup;
        thumbnail = Curve.linear();
    }

    /** Follow the model (the panel redraws every frame). */
    function refresh():Void {
        var sequencer:Dynamic = common.sequencer;
        if (!Std.isOfType(sequencer, ICurveSource)) return;
        var next = (cast sequencer : ICurveSource).curveState(getUID());
        if (next == null) return;
        state = next;
        if (next.text != shownText) {
            shownText = next.text;
            var parsed = Curve.tryParse(next.text);
            thumbnail = parsed == null ? Curve.linear() : parsed;
        }
        if (editor != null) editor.model.setState(next);
    }

    public function hasOverlay():Bool return editor != null;

    function openEditor():Void {
        if (editor != null) return;
        var anchor = {x: left, y: top, width: width, height: height};
        var model = new CurveEditorModel(label, popup, anchor, panelSize.x, panelSize.y,
            text -> common.sequencer.textSubmitted(getUID(), text));
        editor = new CurveEditor(model, colour);
        refresh();
        if (view != null) view.addOverlay(editor);
    }

    function closeEditor():Void {
        if (editor == null) return;
        if (view != null) view.removeOverlay(editor);
        editor = null;
    }

    override public function handleMouseDown(point:WindowPoint):Bool {
        if (editor != null) {
            if (editor.model.inField(point.x, point.y)) {
                if (view != null) view.editText(editor.formula);
            } else if (!editor.model.mouseDown(point.x, point.y)) {
                closeEditor();
            }
            return true;
        }
        if (!common.inBounds(point)) return false;
        openEditor();
        return true;
    }

    override public function handleMouseDragged(point:WindowPoint):Bool {
        if (editor != null) editor.model.mouseDrag(point.x, point.y);
        return true;
    }

    override public function handleMouseUp(point:WindowPoint):Bool {
        if (editor != null) editor.model.mouseUp(point.x, point.y);
        return true;
    }

    override public function draw(ctx:CanvasRenderingContext2D):Void {
        refresh();
        Paint.face(ctx, left, top, width, height, editor != null, false);
        var m = 4.0;
        var w = width - m * 2, h = height - m * 2;
        if (w <= 0 || h <= 0) return;
        var ys = thumbnail.sample(THUMB_SAMPLES);
        ctx.save();
        ctx.lineWidth = 1.5;
        ctx.strokeStyle = Paint.css(colour);
        ctx.beginPath();
        for (i in 0...ys.length) {
            var px = left + m + w * i / (ys.length - 1);
            var py = top + m + h * (1 - ys[i]);
            if (i == 0) ctx.moveTo(px, py) else ctx.lineTo(px, py);
        }
        ctx.stroke();
        if (state != null && state.error != null) {
            ctx.fillStyle = Paint.css(CurveEditor.ERROR_COLOUR);
            Paint.circle(ctx, left + width - 6, top + 6, 3);
            ctx.fill();
        }
        ctx.restore();
    }
}
