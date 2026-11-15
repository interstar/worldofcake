package worldofcake.ui;

import openfl.display.Sprite;
import worldofcake.IControlPanelView;

class ControlValueViewBase extends Sprite implements IControlPanelView {
    private var valueControls:Array<IValueControl>;
    private var displays:Array<IDisplayWidget> = [];

    public function new() {
        super();
        valueControls = [];
    }

    public function redrawDirty():Void {}

    public function addValueControl(control:IValueControl):Void {
        valueControls.push(control);
        addChild(cast control);
    }

    /** A display widget (generated `addDisplay` hook); refreshed every frame by `refreshDisplays`. */
    public function addDisplay(display:IDisplayWidget):Void {
        displays.push(display);
        addChild(cast display);
    }

    public function refreshDisplays():Void {
        for (display in displays) display.refresh();
    }

    public function redrawValueControl(uid:Int):Bool {
        for (control in valueControls) {
            if (control.getUID() == uid) {
                control.redraw();
                return true;
            }
        }
        return false;
    }
}
