package worldofcake.web;

import js.Browser;
import js.html.CanvasElement;
import js.html.CanvasRenderingContext2D;
import js.html.DivElement;
import js.html.Element;
import js.html.InputElement;
import js.html.PointerEvent;
import worldofcake.WindowPoint;
import worldofcake.ui.IComponent;
import worldofcake.ui.IOverlayOwner;
import worldofcake.web.ui.ITextEditable;
import worldofcake.web.ui.WebPanelView;

/**
    A world's panel on a page: a canvas filling the container's width at the
    panel's aspect ratio, with mouse/touch input going to the panel's widgets.

    JS:
        const panel = new WoC.Panel(containerElement, world);  // world: WoC.Gbloink etc.
        // each frame, after advancing the world:
        panel.draw();            // draw the world as it is now
        panel.draw(snapshot);    // or draw the play area from an earlier world.snapshot()
        panel.destroy();

    The panel never advances time; the host does (`world.advanceTime(dt)`).
**/
@:expose("WoC.Panel")
class WebPanel {
    public var view(default, null):WebPanelView;
    public var canvas(default, null):CanvasElement;
    var world:IWebWorld;
    var wrapper:DivElement;
    var ctx:CanvasRenderingContext2D;
    var active:IComponent;
    var editor:InputElement;
    var cssWidth:Float = -1;
    var pixelRatio:Float = 1;
    var listeners:Array<{name:String, fn:Dynamic}> = [];

    public function new(container:Element, world:IWebWorld) {
        this.world = world;
        view = world.createView();
        view.textEditor = openEditor;
        var doc = Browser.document;
        wrapper = doc.createDivElement();
        wrapper.className = "woc-panel";
        wrapper.style.position = "relative";
        wrapper.style.width = "100%";
        canvas = doc.createCanvasElement();
        canvas.style.display = "block";
        canvas.style.width = "100%";
        canvas.style.setProperty("touch-action", "none");
        canvas.style.setProperty("user-select", "none");
        wrapper.appendChild(canvas);
        container.appendChild(wrapper);
        ctx = canvas.getContext2d();
        listen("pointerdown", onDown);
        listen("pointermove", onMove);
        listen("pointerup", onUp);
        listen("pointercancel", onUp);
        listen("contextmenu", function(e:js.html.Event) e.preventDefault());
        resize();
    }

    /** Panel size in panel units (the generated layout's size). */
    public function panelWidth():Float return view.panelWidth;
    public function panelHeight():Float return view.panelHeight;

    /** Draw the panel. `snapshot` (a `world.snapshot()`) sets what the play area shows; default: the world now. */
    public function draw(?snapshot:Dynamic):Void {
        if (wrapper.clientWidth != cssWidth || Browser.window.devicePixelRatio != pixelRatio) resize();
        if (cssWidth <= 0) return;
        var k = pixelRatio * cssWidth / view.panelWidth;
        ctx.setTransform(k, 0, 0, k, 0, 0);
        view.draw(ctx, snapshot != null ? snapshot : world.snapshot());
    }

    public function destroy():Void {
        closeEditor(false);
        for (l in listeners) canvas.removeEventListener(l.name, l.fn);
        listeners = [];
        if (wrapper.parentNode != null) wrapper.parentNode.removeChild(wrapper);
    }

    function listen(name:String, fn:Dynamic):Void {
        canvas.addEventListener(name, fn);
        listeners.push({name: name, fn: fn});
    }

    function resize():Void {
        cssWidth = wrapper.clientWidth;
        pixelRatio = Browser.window.devicePixelRatio > 0 ? Browser.window.devicePixelRatio : 1;
        var cssHeight = cssWidth * view.panelHeight / view.panelWidth;
        canvas.style.height = cssHeight + "px";
        canvas.width = Std.int(Math.max(1, Math.round(cssWidth * pixelRatio)));
        canvas.height = Std.int(Math.max(1, Math.round(cssHeight * pixelRatio)));
    }

    function toPanel(e:PointerEvent):WindowPoint {
        var r = canvas.getBoundingClientRect();
        var k = r.width > 0 ? view.panelWidth / r.width : 1;
        return new WindowPoint((e.clientX - r.left) * k, (e.clientY - r.top) * k);
    }

    function onDown(e:PointerEvent):Void {
        if (e.button != 0) return;
        closeEditor(true);
        var p = toPanel(e);
        // An open popup takes every press first (see IOverlayOwner).
        for (c in view.components) {
            if (Std.isOfType(c, IOverlayOwner) && (cast c : IOverlayOwner).hasOverlay()) {
                c.handleMouseDown(p);
                active = c;
                canvas.setPointerCapture(e.pointerId);
                e.preventDefault();
                return;
            }
        }
        for (c in view.components) {
            if (c.handleMouseDown(p)) {
                active = c;
                canvas.setPointerCapture(e.pointerId);
                e.preventDefault();
                return;
            }
        }
    }

    function onMove(e:PointerEvent):Void {
        if (active != null) active.handleMouseDragged(toPanel(e));
    }

    function onUp(e:PointerEvent):Void {
        if (active == null) return;
        active.handleMouseUp(toPanel(e));
        active = null;
    }

    var editing:ITextEditable;

    function openEditor(input:ITextEditable):Void {
        closeEditor(true);
        var r = input.fieldRect();
        var k = cssWidth / view.panelWidth;
        var field = Browser.document.createInputElement();
        field.type = "text";
        field.value = input.getText();
        var s = field.style;
        s.position = "absolute";
        s.left = (r.x * k) + "px";
        s.top = (r.y * k) + "px";
        s.width = (r.width * k) + "px";
        s.height = (r.height * k) + "px";
        s.boxSizing = "border-box";
        s.padding = "0 " + (6 * k) + "px";
        s.border = "1px solid #8A93A3";
        s.borderRadius = (4 * k) + "px";
        s.font = (13 * k) + "px " + (input.monospace() ? "monospace" : worldofcake.web.ui.Paint.FONT);
        s.color = "#3A3F48";
        s.background = "#fff";
        s.outline = "none";
        field.addEventListener("keydown", function(e:js.html.KeyboardEvent) {
            if (e.key == "Enter") closeEditor(true);
            else if (e.key == "Escape") closeEditor(false);
            e.stopPropagation();
        });
        field.addEventListener("blur", function(_) closeEditor(true));
        editor = field;
        editing = input;
        input.editing = true;
        wrapper.appendChild(field);
        // After the pointer events that opened it, or the click would take focus away again.
        Browser.window.setTimeout(function() { if (editor == field) { field.focus(); field.select(); } }, 0);
    }

    function closeEditor(submit:Bool):Void {
        if (editor == null) return;
        var field = editor, input = editing;
        editor = null;
        editing = null;
        input.editing = false;
        if (submit && field.value != input.getText()) input.submit(field.value);
        if (field.parentNode != null) field.parentNode.removeChild(field);
    }
}
