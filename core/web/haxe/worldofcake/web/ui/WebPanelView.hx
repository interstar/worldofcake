package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;
import worldofcake.ui.IComponent;

/**
    Base for an app's web panel view: the generated composition adds widgets to it
    through the same hooks the OpenFL views have (`addChild`, `addValueControl`,
    `setPlayArea`, `setSemanticSelect`, `addDisplay`, plus app-specific ones in subclasses).

    The panel redraws everything each frame. The play area is drawn from a
    snapshot (plain data, the app's `snapshot()`), so a host can show the world
    at another moment than the live model (e.g. Strudel's audible playhead).
    Controls show and change the live model. Display widgets (`addDisplay`) show
    the snapshot's `displays`, so they match the play area's moment.
**/
class WebPanelView {
    public var panelWidth(default, null):Float;
    public var panelHeight(default, null):Float;
    public var background:Int = 0xF1EFEA;
    /** Interactive components in hit-test order (the composition's list, plus any the view adds). */
    public var components:Array<IComponent> = [];
    /** Set by the host: opens a real text field over a `TextInput` (or other editable text). */
    public var textEditor:ITextEditable->Void;

    var widgets:Array<IWidget> = [];
    var playArea:PlayArea;
    var displays:Array<IDisplayWidget> = [];
    /** Popups (e.g. a curve editor), drawn over everything, in the order they opened. */
    var overlays:Array<IWidget> = [];

    public function new(panelWidth:Float, panelHeight:Float) {
        this.panelWidth = panelWidth;
        this.panelHeight = panelHeight;
    }

    public function addChild(widget:IWidget):Void {
        widgets.push(widget);
        if (Std.isOfType(widget, TextInput)) (cast widget : TextInput).view = this;
        if (Std.isOfType(widget, CurveButton)) (cast widget : CurveButton).view = this;
    }

    public function addValueControl(control:IValueWidget):Void {
        control.valueSource = modelValue;
        addChild(control);
    }

    public function setPlayArea(area:PlayArea):Void {
        playArea = area;
        addChild(area);
    }

    public function setSemanticSelect(select:SemanticSelect):Void addChild(select);

    public function addDisplay(display:IDisplayWidget):Void {
        displays.push(display);
        addChild(display);
    }

    public function editText(input:ITextEditable):Void {
        if (textEditor != null) textEditor(input);
    }

    /** Shows `widget` over the whole panel until `removeOverlay`. Its owner routes the input to it. */
    public function addOverlay(widget:IWidget):Void {
        if (overlays.indexOf(widget) < 0) overlays.push(widget);
    }

    public function removeOverlay(widget:IWidget):Void overlays.remove(widget);

    /** Model-owned value shown by a value control, or null to keep the control's own. */
    function modelValue(uid:Int):Null<Float> return null;

    /** Bring selections etc. in step with the live model; called before each draw. */
    function sync():Void {}

    /** Draw the play area from a snapshot. The context is translated to the area's top-left and clipped to it. */
    function drawPlayArea(ctx:CanvasRenderingContext2D, snapshot:Dynamic, area:PlayArea):Void {}

    /** Anything drawn over the widgets (in panel space). */
    function drawOverlay(ctx:CanvasRenderingContext2D, snapshot:Dynamic):Void {}

    public function draw(ctx:CanvasRenderingContext2D, snapshot:Dynamic):Void {
        sync();
        var data:Array<Dynamic> = snapshot == null ? null : snapshot.displays;
        for (display in displays) {
            display.show(data == null ? null : data[display.displayIndex]);
        }
        ctx.fillStyle = Paint.css(background);
        ctx.fillRect(0, 0, panelWidth, panelHeight);
        for (widget in widgets) {
            if (widget == playArea) {
                ctx.save();
                ctx.translate(playArea.left, playArea.top);
                ctx.beginPath();
                ctx.rect(0, 0, playArea.width, playArea.height);
                ctx.clip();
                if (snapshot != null) drawPlayArea(ctx, snapshot, playArea);
                ctx.restore();
            } else {
                widget.draw(ctx);
            }
        }
        if (snapshot != null) drawOverlay(ctx, snapshot);
        for (overlay in overlays) overlay.draw(ctx);
    }
}
