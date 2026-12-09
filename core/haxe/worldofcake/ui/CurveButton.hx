package worldofcake.ui;

import openfl.display.Sprite;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.PopupLayout;
import worldofcake.WindowPoint;
import worldofcake.curve.Curve;
import worldofcake.curve.CurveEditorModel;
import worldofcake.curve.ICurveSource;

/**
    A button showing a small picture of a curve; a click opens a `CurveEditor` over the panel.

    The curve belongs to the model: the button reads it through `ICurveSource.curveState(uid)`
    (the sequencer must implement it) and changes it by submitting curve text
    (`textSubmitted(uid, text)`). Views call `refresh()` when the model may have changed.
**/
class CurveButton extends Sprite implements IComponent implements IOverlayOwner {
    static inline var THUMB_SAMPLES:Int = 32;

    private var common:ComponentCommon;
    private var label:String;
    private var colour:Int;
    private var panelSize:PanelPoint;
    /** The editor's layout: the pop-up page this button `:opens` (docs/POPUPS.md). */
    private var popup:PopupLayout;
    private var shown:CurveState;
    private var thumbnail:Curve;
    private var editor:CurveEditor;

    public function new(uid:Int, panelPos:PanelPoint, size:PanelPoint, windowToPanelMapper:CoordinateMapper,
                        sequencer:ISequencerControl, label:String, colour:Int, panelSize:PanelPoint, popup:PopupLayout) {
        super();
        common = new ComponentCommon(uid, panelPos, size, windowToPanelMapper,
            new LocalPoint(0, 0), new LocalPoint(size.x, size.y), sequencer);
        this.label = label;
        this.colour = colour;
        this.panelSize = panelSize;
        this.popup = popup;
        thumbnail = Curve.linear();
        var windowPos = panelToWindow(panelPos);
        x = windowPos.x;
        y = windowPos.y;
        refresh();
        redraw();
    }

    /** The model's curve state, or null when the sequencer has no curve for this button. */
    function state():Null<CurveState> {
        var sequencer:Dynamic = common.sequencer;
        if (!Std.isOfType(sequencer, ICurveSource)) return null;
        return (cast sequencer : ICurveSource).curveState(getUID());
    }

    /** Follow the model: redraw the picture when the curve changed, and keep an open editor up to date. */
    public function refresh():Void {
        var next = state();
        if (next == null) return;
        var changed = shown == null || next.text != shown.text || next.error != shown.error;
        shown = next;
        if (changed) {
            var parsed = Curve.tryParse(next.text);
            thumbnail = parsed == null ? Curve.linear() : parsed;
            redraw();
        }
        if (editor != null) editor.update(next);
    }

    function redraw():Void {
        var g = graphics;
        g.clear();
        var size = common.getWindowSize();
        Chrome.drawFace(this, size.x, size.y, editor != null, false);
        // The curve, in a box with a little margin; a red corner when the last text had a mistake.
        var m = 4.0;
        var w = size.x - m * 2, h = size.y - m * 2;
        if (w <= 0 || h <= 0) return;
        var ys = thumbnail.sample(THUMB_SAMPLES);
        g.lineStyle(1.5, colour);
        for (i in 0...ys.length) {
            var px = m + w * i / (ys.length - 1);
            var py = m + h * (1 - ys[i]);
            if (i == 0) g.moveTo(px, py) else g.lineTo(px, py);
        }
        g.lineStyle();
        if (shown != null && shown.error != null) {
            g.beginFill(CurveEditor.ERROR_COLOUR);
            g.drawCircle(size.x - 6, 6, 3);
            g.endFill();
        }
    }

    public function hasOverlay():Bool return editor != null;

    function openEditor():Void {
        if (editor != null || parent == null) return;
        var anchor = {x: common.x, y: common.y, width: common.width, height: common.height};
        var model = new CurveEditorModel(label, popup, anchor, panelSize.x, panelSize.y,
            text -> common.sequencer.textSubmitted(getUID(), text));
        editor = new CurveEditor(model, colour, this);
        // On top of everything else in the view.
        parent.addChild(editor);
        refresh();
        redraw();
    }

    function closeEditor():Void {
        if (editor == null) return;
        editor.dispose();
        if (editor.parent != null) editor.parent.removeChild(editor);
        editor = null;
        redraw();
    }

    public function handleMouseDown(point:WindowPoint):Bool {
        if (editor != null) {
            if (!editor.mouseDown(windowToPanel(point))) closeEditor();
            return true;
        }
        if (!common.inBounds(point)) return false;
        openEditor();
        return true;
    }

    public function handleMouseDragged(point:WindowPoint):Bool {
        if (editor != null) editor.mouseDrag(windowToPanel(point));
        return true;
    }

    public function handleMouseUp(point:WindowPoint):Bool {
        if (editor != null) editor.mouseUp(windowToPanel(point));
        return true;
    }

    public function getUID():Int return common.uid;
    public function panelToWindow(p:PanelPoint):WindowPoint return common.panelToWindow(p);
    public function localToPanel(p:LocalPoint):PanelPoint return common.localToPanel(p);
    public function localToWindow(p:LocalPoint):WindowPoint return common.localToWindow(p);
    public function windowToLocal(p:WindowPoint):LocalPoint return common.windowToLocal(p);
    public function windowToPanel(p:WindowPoint):PanelPoint return common.windowToPanel(p);
    public function panelToLocal(p:PanelPoint):LocalPoint return common.panelToLocal(p);
    public function panelLengthToWindowLength(v:Float):Float return common.panelLengthToWindowLength(v);
    public function windowLengthToPanelLength(v:Float):Float return common.windowLengthToPanelLength(v);
    public function localLengthToWindowLength(v:Float):Float return common.localLengthToWindowLength(v);
    public function windowLengthToLocalLength(v:Float):Float return common.windowLengthToLocalLength(v);
    public function getPosition():PanelPoint return common.getPosition();
    public function getSize():PanelPoint return common.getSize();
    public function getMaxPoint():PanelPoint return common.getMaxPoint();
}
