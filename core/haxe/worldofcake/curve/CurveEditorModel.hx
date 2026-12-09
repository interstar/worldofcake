package worldofcake.curve;

import worldofcake.PopupLayout;
import worldofcake.curve.Curve;
import worldofcake.curve.ICurveSource.CurveState;

typedef EditorRect = {x:Float, y:Float, width:Float, height:Float};
typedef CurvePoint = {x:Float, y:Float};

/**
    A curve editor's behaviour, with no drawing: the OpenFL and web editors draw what this says
    and pass it their mouse events, in panel coordinates.

    The editor is a pop-up (docs/POPUPS.md): a graph of the curve (with draggable points when the
    curve is a point list), preset curves, a formula field and a message line. Where each goes
    comes from its `PopupLayout`, generated from a Layla page (core/popups/popups.layla): this
    finds the parts by kind, and lays out only the preset rows inside the presets part. Every change goes out as
    curve text through `submit`, so the model stays the one owner of the curve, and live edits
    reach the music while the user drags. Dragging on a formula curve turns it into points
    (`interp`), as a curve drawn by hand is saved as points.
**/
class CurveEditorModel {
    /** The part kinds a curve editor page needs (the generator checks them too). */
    public static var PARTS(default, never):Array<String> = [
        "popup-title", "close-box", "curve-graph", "curve-presets", "curve-formula", "popup-message"
    ];
    /** Preset rows inside the presets part: at most this tall, with this gap. */
    static inline var ROW_HEIGHT:Float = 24;
    static inline var ROW_GAP:Float = 6;
    /** How near (panel units) a click must be to grab a point. */
    public static inline var HANDLE_RADIUS:Float = 8;
    /** How far outside the graph a dragged point must go to be removed on release. */
    public static inline var REMOVE_DISTANCE:Float = 24;
    /**
        Most points a drawn curve has. Keeps the saved text short enough for native hosts'
        text commands (each point is at most 16 characters).
    **/
    public static inline var MAX_POINTS:Int = 12;
    /** Points a formula curve becomes when the user starts drawing on it. */
    public static inline var SAMPLED_POINTS:Int = 9;

    public static var PRESETS(default, never):Array<{name:String, text:String}> = [
        {name: "Straight", text: "x"},
        {name: "Invert", text: "1 - x"},
        {name: "Ease in", text: "pow(x, 2)"},
        {name: "Ease out", text: "1 - pow(1 - x, 2)"},
        {name: "S-curve", text: "x*x*(3 - 2*x)"},
        {name: "Steps", text: "steps(x, 4)"},
        {name: "Smooth points", text: "smooth((0,0) (0.3,0.6) (0.7,0.4) (1,1))"}
    ];

    public static inline var HINT:String = "Click the graph to add a point; drag a point off to remove it.";

    public var title(default, null):String;
    public var bounds(default, null):EditorRect;
    public var titleRect(default, null):EditorRect;
    public var closeRect(default, null):EditorRect;
    public var graphRect(default, null):EditorRect;
    public var presetRects(default, null):Array<EditorRect>;
    public var fieldRect(default, null):EditorRect;
    public var messageRect(default, null):EditorRect;
    /** False once the user has closed the editor (close box, or a click outside it). */
    public var open(default, null):Bool = true;

    /** The model's curve state, as last given to `setState`. */
    public var state(default, null):CurveState;
    /** The curve in use, compiled from `state.text` (straight when that can't be read). */
    var shownCurve:Curve;

    /** Points being dragged; null when not dragging (the model's curve is shown). */
    var dragPoints:Array<CurvePoint>;
    var dragKind:PointKind;
    var dragIndex:Int = -1;
    /** True while the dragged point is far enough outside the graph to be removed on release. */
    public var removing(default, null):Bool = false;
    var pressedPreset:Int = -1;
    var submit:String->Void;

    /**
        The pop-up `popup` placed near `anchor` (the button that opened it, in panel coordinates)
        and kept inside a panel `panelWidth` x `panelHeight`. `submit` sends curve text to the model.
    **/
    public function new(title:String, popup:PopupLayout, anchor:EditorRect, panelWidth:Float, panelHeight:Float,
                        submit:String->Void) {
        this.title = title;
        this.submit = submit;
        var at = popup.place(anchor, panelWidth, panelHeight);
        layout(popup, at.x, at.y);
        state = {text: Curve.LINEAR_TEXT, draft: Curve.LINEAR_TEXT, error: null, input: Math.NaN};
        shownCurve = Curve.linear();
    }

    function layout(popup:PopupLayout, x:Float, y:Float):Void {
        bounds = {x: x, y: y, width: popup.width, height: popup.height};
        titleRect = popup.partAt("popup-title", x, y);
        closeRect = popup.partAt("close-box", x, y);
        graphRect = popup.partAt("curve-graph", x, y);
        fieldRect = popup.partAt("curve-formula", x, y);
        messageRect = popup.partAt("popup-message", x, y);
        presetRects = presetRows(popup.partAt("curve-presets", x, y), PRESETS.length);
    }

    /** `count` preset rows filling `area` from the top: `ROW_HEIGHT` tall, or less when they don't fit. */
    public static function presetRows(area:EditorRect, count:Int):Array<EditorRect> {
        if (count <= 0) return [];
        var row = Math.min(ROW_HEIGHT, (area.height - ROW_GAP * (count - 1)) / count);
        var gap = count > 1 ? Math.min(ROW_GAP, (area.height - row * count) / (count - 1)) : 0;
        return [for (i in 0...count) {x: area.x, y: area.y + i * (row + gap), width: area.width, height: row}];
    }

    /** The model's curve changed (or a frame passed). Ignored for the curve while a point is dragged. */
    public function setState(next:CurveState):Void {
        if (next == null) return;
        if (next.text != state.text) {
            var parsed = Curve.tryParse(next.text);
            shownCurve = parsed == null ? Curve.linear() : parsed;
        }
        state = next;
    }

    public var dragging(get, never):Bool;
    function get_dragging():Bool return dragIndex >= 0;

    /** The curve to draw: the points being dragged, or the model's curve. */
    public function curve():Curve {
        if (dragPoints != null) {
            var c = pointCurve(dragPoints, dragKind, removing ? dragIndex : -1);
            if (c != null) return c;
        }
        return shownCurve;
    }

    /** The points to draw as handles, or null when the curve is a formula. */
    public function handles():Null<Array<CurvePoint>> {
        return dragPoints != null ? dragPoints : shownCurve.points();
    }

    /** Index into `handles()` of the point being dragged, or -1. */
    public function activeHandle():Int return dragIndex;

    public function pressedPresetIndex():Int return pressedPreset;

    /** The line under the field: the mistake (the music keeps the last good curve), or a hint. */
    public function message():String {
        return state.error == null ? HINT : "Still playing the last good curve. " + state.error;
    }

    public function hasError():Bool return state.error != null;

    /** Graph coordinates of curve point (x, y). */
    public function toGraph(x:Float, y:Float):CurvePoint {
        return {x: graphRect.x + x * graphRect.width, y: graphRect.y + (1 - y) * graphRect.height};
    }

    /** Curve coordinates (clamped to 0..1) of panel point (px, py). */
    public function fromGraph(px:Float, py:Float):CurvePoint {
        return {x: clamp((px - graphRect.x) / graphRect.width, 0, 1), y: clamp(1 - (py - graphRect.y) / graphRect.height, 0, 1)};
    }

    /** True when (px, py) is in the formula field (the widget focuses its text field). */
    public function inField(px:Float, py:Float):Bool return inside(fieldRect, px, py);

    /** The user typed new formula text (Enter, or the field lost focus). */
    public function submitText(text:String):Void {
        if (text != state.draft) submit(text);
    }

    /**
        A press at (px, py). Returns false when it closes the editor (outside it, or the close
        box). A press inside is always taken, so nothing under the popup sees it.
    **/
    public function mouseDown(px:Float, py:Float):Bool {
        if (!inside(bounds, px, py) || inside(closeRect, px, py)) {
            close();
            return false;
        }
        for (i in 0...presetRects.length) {
            if (inside(presetRects[i], px, py)) {
                pressedPreset = i;
                submit(PRESETS[i].text);
                return true;
            }
        }
        if (inside(graphRect, px, py)) startDrag(px, py);
        return true;
    }

    public function mouseDrag(px:Float, py:Float):Void {
        if (dragIndex < 0) return;
        var p = fromGraph(px, py);
        var lo = dragIndex == 0 ? 0.0 : dragPoints[dragIndex - 1].x + 0.001;
        var hi = dragIndex == dragPoints.length - 1 ? 1.0 : dragPoints[dragIndex + 1].x - 0.001;
        dragPoints[dragIndex] = {x: round(clamp(p.x, lo, Math.max(lo, hi))), y: round(p.y)};
        removing = dragPoints.length > 2 && outsideBy(graphRect, px, py) > REMOVE_DISTANCE;
        sendDrag();
    }

    public function mouseUp(px:Float, py:Float):Void {
        pressedPreset = -1;
        if (dragIndex < 0) return;
        if (removing) dragPoints.splice(dragIndex, 1);
        removing = false;
        dragIndex = -1;
        sendDrag();
        dragPoints = null;
    }

    public function close():Void {
        open = false;
        dragIndex = -1;
        dragPoints = null;
        removing = false;
    }

    function startDrag(px:Float, py:Float):Void {
        var points = shownCurve.points();
        dragKind = points == null ? Linear : shownCurve.pointKind();
        dragPoints = points != null ? points : sampledPoints(shownCurve, SAMPLED_POINTS);
        dragIndex = nearestHandle(dragPoints, px, py);
        if (dragIndex < 0) {
            var p = fromGraph(px, py);
            dragIndex = insertPoint(dragPoints, {x: round(p.x), y: round(p.y)});
        }
        removing = false;
        sendDrag();
    }

    function sendDrag():Void {
        var c = pointCurve(dragPoints, dragKind, removing ? dragIndex : -1);
        if (c == null) return;
        // Shown at once, so releasing doesn't flash the old curve before the model's state arrives.
        shownCurve = c;
        if (c.text != state.text) submit(c.text);
    }

    function nearestHandle(points:Array<CurvePoint>, px:Float, py:Float):Int {
        var best = -1;
        var bestDistance = HANDLE_RADIUS;
        for (i in 0...points.length) {
            var g = toGraph(points[i].x, points[i].y);
            var d = Math.sqrt((g.x - px) * (g.x - px) + (g.y - py) * (g.y - py));
            if (d <= bestDistance) {
                best = i;
                bestDistance = d;
            }
        }
        return best;
    }

    // ---- point lists (static, for tests and other editors) ----

    /** `count` points evenly spaced along `curve`, from x = 0 to x = 1. */
    public static function sampledPoints(curve:Curve, count:Int):Array<CurvePoint> {
        return [for (i in 0...count) {
            var x = i / (count - 1);
            {x: round(x), y: round(curve.map(x))};
        }];
    }

    /**
        Inserts `p` in x order and returns its index. When the list is full, or a point already
        sits at that x, nothing is added and the nearest point's index is returned instead.
    **/
    public static function insertPoint(points:Array<CurvePoint>, p:CurvePoint):Int {
        var nearest = 0;
        for (i in 0...points.length) {
            if (Math.abs(points[i].x - p.x) < Math.abs(points[nearest].x - p.x)) nearest = i;
        }
        if (points.length >= MAX_POINTS || (points.length > 0 && Math.abs(points[nearest].x - p.x) < 0.002)) return nearest;
        var at = 0;
        while (at < points.length && points[at].x < p.x) at++;
        points.insert(at, p);
        return at;
    }

    /** The curve through `points` (leaving out index `skip`), or null when there are none. */
    public static function pointCurve(points:Array<CurvePoint>, kind:PointKind, skip:Int = -1):Null<Curve> {
        var kept = [for (i in 0...points.length) if (i != skip) points[i]];
        if (kept.length == 0) return null;
        try {
            return Curve.fromPoints(kept, kind);
        } catch (_:CurveError) {
            return null;
        }
    }

    // ---- helpers ----

    /** Points are saved to 4 decimal places, as `Curve.formatNumber` writes them. */
    static inline function round(v:Float):Float return Math.round(v * 10000) / 10000;

    static inline function clamp(v:Float, lo:Float, hi:Float):Float return v < lo ? lo : (v > hi ? hi : v);

    public static function inside(r:EditorRect, px:Float, py:Float):Bool {
        return px >= r.x && px <= r.x + r.width && py >= r.y && py <= r.y + r.height;
    }

    static function outsideBy(r:EditorRect, px:Float, py:Float):Float {
        var dx = Math.max(Math.max(r.x - px, px - (r.x + r.width)), 0);
        var dy = Math.max(Math.max(r.y - py, py - (r.y + r.height)), 0);
        return Math.max(dx, dy);
    }
}
