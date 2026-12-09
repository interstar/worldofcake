package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.WindowPoint;

/**
    Single-line text parameter (as `worldofcake.ui.TextInput`). Drawn on the canvas;
    a click asks the view for a real text field over it (`WebPanelView.editText`),
    and the result reaches the model as `textSubmitted(uid, text)`.
**/
class TextInput extends WidgetBase implements ITextEditable {
    public static inline var FIELD_HEIGHT:Float = 26;
    public var view:WebPanelView;
    /** True while a text field is open over this input. */
    public var editing:Bool = false;
    var text:String;

    public function new(uid:Int, panelPos:PanelPoint, panelSize:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencerControl, defaultText:String) {
        super(uid, panelPos, panelSize, mapper, new LocalPoint(0, 0), new LocalPoint(panelSize.x, panelSize.y), sequencer);
        text = defaultText == null ? "" : defaultText;
    }

    public function getText():String return text;
    public function monospace():Bool return false;
    public function setText(value:String):Void text = value == null ? "" : value;

    public function submit(value:String):Void {
        setText(value);
        common.sequencer.textSubmitted(getUID(), text);
    }

    /** The field's rectangle in panel space: one line, vertically centred in the cell. */
    public function fieldRect():{x:Float, y:Float, width:Float, height:Float} {
        var h = Math.min(height, FIELD_HEIGHT);
        return {x: left, y: top + (height - h) * 0.5, width: width, height: h};
    }

    override public function handleMouseDown(point:WindowPoint):Bool {
        if (!common.inBounds(point)) return false;
        if (view != null) view.editText(this);
        return true;
    }

    override public function handleMouseDragged(point:WindowPoint):Bool return common.inBounds(point);
    override public function handleMouseUp(point:WindowPoint):Bool return common.inBounds(point);

    override public function draw(ctx:CanvasRenderingContext2D):Void {
        var r = fieldRect();
        Paint.fillRoundRect(ctx, r.x + 0.5, r.y + 0.5, r.width - 1, r.height - 1, Paint.CORNER, Paint.FACE, 1, Paint.BORDER);
        if (!editing) Paint.text(ctx, text, r.x + 6, r.y, r.width - 12, r.height, Paint.TEXT, 13, false, "left");
    }
}
