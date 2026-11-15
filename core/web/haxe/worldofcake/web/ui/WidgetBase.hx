package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.CoordinateMapper;
import worldofcake.ISequencerControl;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.WindowPoint;
import worldofcake.ui.ComponentCommon;
import worldofcake.ui.IComponent;

/**
    Interactive web widget: the shared `ComponentCommon` (hit testing, coordinate
    mapping, sequencer) plus a Canvas2D `draw`. Web panels use an identity
    window-to-panel mapper, so "window" points are panel points.
**/
class WidgetBase implements IComponent implements IWidget {
    private var common:ComponentCommon;

    public function new(uid:Int, panelPos:PanelPoint, panelSize:PanelPoint, mapper:CoordinateMapper,
                        localMin:LocalPoint, localMax:LocalPoint, sequencer:ISequencerControl) {
        common = new ComponentCommon(uid, panelPos, panelSize, mapper, localMin, localMax, sequencer);
    }

    public function draw(ctx:CanvasRenderingContext2D):Void {}

    public function handleMouseDown(p:WindowPoint):Bool return false;
    public function handleMouseDragged(p:WindowPoint):Bool return false;
    public function handleMouseUp(p:WindowPoint):Bool return false;

    public var left(get, never):Float;
    public var top(get, never):Float;
    public var width(get, never):Float;
    public var height(get, never):Float;
    inline function get_left():Float return common.x;
    inline function get_top():Float return common.y;
    inline function get_width():Float return common.width;
    inline function get_height():Float return common.height;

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
