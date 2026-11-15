package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.WindowPoint;

/** Momentary button (as `worldofcake.ui.Button`): `buttonPressed(uid)` on press. */
class Button extends WidgetBase {
    var label:String;
    var colour:Int;
    var icon:Array<Float>;
    var pressed:Bool = false;

    public function new(uid:Int, panelPos:PanelPoint, panelSize:PanelPoint, mapper:CoordinateMapper,
                        sequencer:ISequencerControl, label:String, colour:Int, ?icon:Array<Float>) {
        super(uid, panelPos, panelSize, mapper, new LocalPoint(0, 0), new LocalPoint(panelSize.x, panelSize.y), sequencer);
        this.label = label;
        this.colour = colour;
        this.icon = icon;
    }

    override public function handleMouseDown(point:WindowPoint):Bool {
        if (!common.inBounds(point)) return false;
        pressed = true;
        common.sequencer.buttonPressed(getUID());
        return true;
    }

    override public function handleMouseDragged(point:WindowPoint):Bool return common.inBounds(point);

    override public function handleMouseUp(point:WindowPoint):Bool {
        pressed = false;
        return true;
    }

    override public function draw(ctx:CanvasRenderingContext2D):Void {
        Paint.face(ctx, left, top, width, height, false, pressed);
        Paint.content(ctx, left, top, width, height, label, icon, colour);
    }
}
