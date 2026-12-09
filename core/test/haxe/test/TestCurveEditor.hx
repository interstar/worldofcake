package test;

import worldofcake.PopupLayout;
import worldofcake.curve.Curve;
import worldofcake.curve.CurveEditorModel;
import worldofcake.curve.LiveCurve;

/** The curve editor's behaviour, without drawing: what it submits for presses and drags. */
class TestCurveEditor {
    static var failures = 0;

    static function check(name:String, condition:Bool):Void {
        Sys.println((condition ? "PASS " : "FAIL ") + name);
        if (!condition) failures++;
    }

    /** The core curve editor page (core/popups/popups.layla) as the generator lays it out. */
    static function editorLayout():PopupLayout {
        return new PopupLayout("curveeditor", "curve-editor", 400, 332, [
            new PopupPart("title", "popup-title", 12, 12, 344, 20),
            new PopupPart("close", "close-box", 368, 12, 20, 20),
            new PopupPart("graph", "curve-graph", 12, 40, 220, 220),
            new PopupPart("presets", "curve-presets", 244, 40, 144, 220),
            new PopupPart("formula", "curve-formula", 12, 268, 376, 26),
            new PopupPart("message", "popup-message", 12, 302, 376, 18)
        ]);
    }

    static function near(a:Float, b:Float, epsilon:Float = 1e-6):Bool return Math.abs(a - b) <= epsilon;

    /** An editor wired to a LiveCurve, as a model would be: submitted text goes back as its state. */
    static function make(text:String):{editor:CurveEditorModel, curve:LiveCurve, sent:Array<String>} {
        var curve = new LiveCurve(text);
        var sent:Array<String> = [];
        var editor:CurveEditorModel = null;
        editor = new CurveEditorModel("Lane 1 curve", editorLayout(), {x: 500, y: 500, width: 100, height: 26}, 1200, 600, function(t) {
            sent.push(t);
            curve.setText(t);
            editor.setState({text: curve.text, draft: curve.draftText, error: curve.error == null ? null : curve.error.message, input: 0.5});
        });
        editor.setState({text: curve.text, draft: curve.draftText, error: null, input: 0.5});
        return {editor: editor, curve: curve, sent: sent};
    }

    static function testPlacement():Void {
        var e = make("x").editor;
        var b = e.bounds;
        check("editor sits above its button", b.y + b.height <= 500 && b.x <= 550 && b.x + b.width >= 550);
        var low = new CurveEditorModel("t", editorLayout(), {x: 1150, y: 10, width: 40, height: 20}, 1200, 600, _ -> {});
        check("editor stays inside the panel", low.bounds.x + low.bounds.width <= 1200 && low.bounds.y >= 0);
        check("editor goes below a button at the top", low.bounds.y >= 30);
    }

    static function testLayoutFromPage():Void {
        var e = make("x").editor;
        var b = e.bounds;
        check("editor is the page's size", b.width == 400 && b.height == 332);
        check("graph is the page's graph part", e.graphRect.x == b.x + 12 && e.graphRect.y == b.y + 40 && e.graphRect.width == 220);
        check("preset rows fill the presets part from the top", e.presetRects[0].x == b.x + 244 && e.presetRects[0].y == b.y + 40
            && e.presetRects[0].height == 24 && e.presetRects[1].y == b.y + 70);
        var rows = CurveEditorModel.presetRows({x: 0, y: 0, width: 100, height: 60}, 7);
        check("preset rows shrink to fit a small presets part", rows.length == 7 && rows[6].y + rows[6].height <= 60 + 1e-9);
        var missing = new PopupLayout("broken", "curve-editor", 100, 100, [new PopupPart("title", "popup-title", 0, 0, 10, 10)]);
        var threw = false;
        try new CurveEditorModel("t", missing, {x: 0, y: 0, width: 1, height: 1}, 500, 500, _ -> {}) catch (_:Dynamic) threw = true;
        check("a page missing a part is refused", threw);
    }

    static function testPresetsAndClose():Void {
        var t = make("x");
        var r = t.editor.presetRects[1];
        check("press inside is taken", t.editor.mouseDown(r.x + 2, r.y + 2));
        check("preset submits its curve", t.sent[0] == CurveEditorModel.PRESETS[1].text && t.curve.text == "1 - x");
        t.editor.mouseUp(r.x + 2, r.y + 2);
        for (p in CurveEditorModel.PRESETS) check("preset " + p.name + " is a valid curve", Curve.check(p.text) == null);
        check("press outside closes", !t.editor.mouseDown(0, 0) && !t.editor.open);
        var c = make("x");
        var close = c.editor.closeRect;
        check("close box closes", !c.editor.mouseDown(close.x + 5, close.y + 5) && !c.editor.open);
    }

    static function testDrawingOnAFormula():Void {
        var t = make("pow(x, 2)");
        check("formula has no handles", t.editor.handles() == null);
        // Press in the middle of the graph, away from the curve's sampled points.
        var g = t.editor.toGraph(0.56, 0.9);
        t.editor.mouseDown(g.x, g.y);
        var points = t.curve.curve.points();
        check("drawing on a formula makes points", points != null && t.curve.curve.pointKind() == Linear);
        check("formula sampled plus the new point", points.length == CurveEditorModel.SAMPLED_POINTS + 1);
        check("new point is where the press was", near(t.curve.map(0.56), 0.9, 1e-3));
        check("sampled points follow the formula", near(t.curve.map(0.25), 0.0625, 1e-3));
        var to = t.editor.toGraph(0.56, 0.2);
        t.editor.mouseDrag(to.x, to.y);
        check("dragging submits live", near(t.curve.map(0.56), 0.2, 1e-3));
        t.editor.mouseUp(to.x, to.y);
        check("released curve stays", near(t.curve.map(0.56), 0.2, 1e-3) && !t.editor.dragging);
        check("text fits a native text command", t.curve.text.length < 256);
    }

    static function testMovingAndRemovingPoints():Void {
        var t = make("interp((0,0) (0.5,0.5) (1,1))");
        check("point curve shows handles", t.editor.handles().length == 3);
        var p = t.editor.toGraph(0.5, 0.5);
        t.editor.mouseDown(p.x + 3, p.y - 2);
        check("press near a point grabs it", t.editor.activeHandle() == 1 && t.editor.handles().length == 3);
        var past = t.editor.toGraph(1.2, 0.7);
        t.editor.mouseDrag(past.x, past.y);
        var dragged = t.editor.handles()[1];
        check("a point can't pass its neighbour", dragged.x < 1 && dragged.x > 0.99 && near(dragged.y, 0.7, 1e-3));
        var off = t.editor.graphRect;
        t.editor.mouseDrag(off.x + off.width / 2, off.y + off.height + CurveEditorModel.REMOVE_DISTANCE + 10);
        check("dragging off marks for removal", t.editor.removing);
        check("removal plays at once", t.curve.curve.points().length == 2);
        t.editor.mouseUp(off.x + off.width / 2, off.y + off.height + CurveEditorModel.REMOVE_DISTANCE + 10);
        check("released off the graph removes the point", t.curve.text == "interp((0,0) (1,1))");

        var two = make("interp((0,0) (1,1))");
        var end = two.editor.toGraph(1, 1);
        two.editor.mouseDown(end.x, end.y);
        two.editor.mouseDrag(end.x, end.y + 400);
        check("the last two points can't be removed", !two.editor.removing);
        two.editor.mouseUp(end.x, end.y + 400);
        check("an end point moves in y only", two.curve.text == "interp((0,0) (1,0))");
    }

    static function testKindKeptAndLimit():Void {
        var t = make("smooth((0,0) (1,1))");
        var g = t.editor.toGraph(0.5, 0.8);
        t.editor.mouseDown(g.x, g.y);
        t.editor.mouseUp(g.x, g.y);
        check("smooth points stay smooth", t.curve.curve.pointKind() == Smooth && t.curve.curve.points().length == 3);
        var full = [for (i in 0...CurveEditorModel.MAX_POINTS) {x: i / (CurveEditorModel.MAX_POINTS - 1), y: 0.0}];
        var at = CurveEditorModel.insertPoint(full, {x: 0.51, y: 1.0});
        check("a full list adds nothing", full.length == CurveEditorModel.MAX_POINTS && at >= 0);
        var longest = Curve.fromPoints([for (i in 0...CurveEditorModel.MAX_POINTS) {x: 0.1234 + i * 0.0001, y: 0.5678}], Smooth);
        check("the longest drawn curve fits a native text command", longest.text.length < 256);
    }

    static function testTypedText():Void {
        var t = make("x");
        t.editor.submitText("pow(x,");
        check("a mistake shows a message", t.editor.hasError() && t.editor.message().indexOf("last good curve") >= 0);
        check("a mistake keeps the curve", t.editor.curve().text == "x");
        t.editor.submitText("pow(x,");
        check("unchanged text isn't sent again", t.sent.length == 1);
        t.editor.submitText("sqrt(x)");
        check("fixed text clears the message", !t.editor.hasError() && t.editor.message() == CurveEditorModel.HINT);
    }

    public static function main():Void {
        testPlacement();
        testLayoutFromPage();
        testPresetsAndClose();
        testDrawingOnAFormula();
        testMovingAndRemovingPoints();
        testKindKeptAndLimit();
        testTypedText();
        if (failures > 0) {
            Sys.println('$failures curve editor test(s) failed');
            Sys.exit(1);
        }
        Sys.println("All curve editor tests passed");
    }
}
