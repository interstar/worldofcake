package worldofcake.web.ui;

import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.WindowPoint;

/**
    An app's play area: mouse input goes to the model in the area's local space
    (`sequencer.mouseDown(uid, local)` etc.). The view draws it (`WebPanelView.drawPlayArea`).
**/
class PlayArea extends WidgetBase {
    public function new(uid:Int, pos:PanelPoint, size:PanelPoint, mapper:CoordinateMapper,
                        localMin:LocalPoint, localMax:LocalPoint, sequencer:ISequencerControl) {
        super(uid, pos, size, mapper, localMin, localMax, sequencer);
    }

    override public function handleMouseDown(p:WindowPoint):Bool return common.handleMouseDown(p);
    override public function handleMouseDragged(p:WindowPoint):Bool return common.handleMouseDragged(p);
    override public function handleMouseUp(p:WindowPoint):Bool return common.handleMouseUp(p);

    /** Local point to a point relative to the area's top-left, in panel units (for drawing). */
    public function localToArea(x:Float, y:Float):{x:Float, y:Float} {
        var p = common.localToPanel(new LocalPoint(x, y));
        return {x: p.x - common.x, y: p.y - common.y};
    }

    /** A local length in panel units. */
    public function localLength(v:Float):Float return common.localLengthToWindowLength(v);
}
