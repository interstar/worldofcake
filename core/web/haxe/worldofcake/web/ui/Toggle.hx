package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.WindowPoint;

/** Latching toggle (as `worldofcake.ui.Toggle`). Model-owned values (pause, mute) come from `controlValue`. */
class Toggle extends WidgetBase {
    var label:String;
    var colour:Int;
    var icon:Array<Float>;
    var localValue:Bool;

    public function new(uid:Int, panelPos:PanelPoint, panelSize:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencerControl, label:String, defaultValue:Bool, colour:Int, ?icon:Array<Float>) {
        super(uid, panelPos, panelSize, mapper, new LocalPoint(0, 0), new LocalPoint(panelSize.x, panelSize.y), sequencer);
        this.label = label;
        this.localValue = defaultValue;
        this.colour = colour;
        this.icon = icon;
    }

    public function setValue(v:Bool):Void localValue = v;

    public function currentValue():Bool {
        var modelValue = common.sequencer.controlValue(getUID());
        return modelValue == null ? localValue : modelValue > 0.5;
    }

    override public function handleMouseDown(point:WindowPoint):Bool {
        if (!common.inBounds(point)) return false;
        localValue = !currentValue();
        common.sequencer.newValue(getUID(), localValue ? 1.0 : 0.0);
        return true;
    }

    override public function handleMouseUp(point:WindowPoint):Bool return true;

    override public function draw(ctx:CanvasRenderingContext2D):Void {
        Paint.face(ctx, left, top, width, height, currentValue(), false);
        Paint.content(ctx, left, top, width, height, label, icon, colour);
    }
}
