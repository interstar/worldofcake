package kdiagram.web;

import worldofcake.bridge.KDiagramHarness;
import generated.kdiagram.KDiagramCompositionGenerated;
import worldofcake.web.IWebWorld;
import worldofcake.web.WebSupport;
import worldofcake.web.ui.WebPanelView;

typedef KDiagramSnapshot = {
    time:Float, revision:Int, paused:Bool, muted:Bool,
    radius:Float, terminus:Bool, selected:Int,
    nodes:Array<{type:Int, x:Float, y:Float, arcs:Array<Int>}>,
    cursors:Array<{x:Float, y:Float, targetX:Float, targetY:Float, colour:Int, channel:Int, moving:Bool}>,
    outputs:Array<Float>,
    /** Display widgets' data (`WebSupport.displays`), in display-index order. */
    displays:Array<Dynamic>
};

/**
    K-Diagram for the web target. In Strudel v1 it is a controller: hosts read
    `outputs()` (red X, red Y, green X, green Y, blue X, blue Y; 0..1).
    JS: `const kd = new WoC.KDiagram(seed?)`. Network and cursor coordinates
    are in the model's -1..1 space; `click(x, y)` takes the same space.
**/
@:expose("WoC.KDiagram")
class KDiagramWeb extends KDiagramHarness implements IWebWorld {
    public function new(?seed:Int) {
        super(seed == null ? WebSupport.randomSeed() : seed);
    }

    public function drainEvents():Array<WebEvent> return WebSupport.drain(sequencer);

    public function outputs():Array<Float> return WebSupport.outputs(sequencer);

    public function outputIds():Array<String> return WebSupport.outputIds(sequencer);

    public function controlValue(uid:Int):Null<Float> return inst == null ? null : inst.controlValue(uid);

    public function createView():WebPanelView {
        var view = new KDiagramWebView(inst);
        view.components = KDiagramCompositionGenerated.build(inst,
            WebSupport.identityMapper(view.panelWidth, view.panelHeight), view);
        return view;
    }

    public function snapshot():KDiagramSnapshot {
        if (inst == null) return null;
        return {
            time: logicalTime(),
            revision: stateRevision(),
            paused: paused(),
            muted: muted(),
            radius: radius(),
            terminus: terminusEnabled(),
            selected: selected(),
            nodes: [for (i in 0...nodeCount()) {
                type: nodeType(i), x: nodeX(i), y: nodeY(i),
                arcs: [for (a in 0...nodeArcCount(i)) arcDestination(i, a)]
            }],
            cursors: [for (i in 0...3) {
                x: cursorX(i), y: cursorY(i), targetX: cursorTargetX(i), targetY: cursorTargetY(i),
                colour: cursorColour(i), channel: cursorChannel(i), moving: cursorMoving(i)
            }],
            outputs: outputs(),
            displays: WebSupport.displays(sequencer)
        };
    }
}
