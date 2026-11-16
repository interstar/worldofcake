package gbloink.web;

import gbloink.Gbloink;
import gbloink.GbloinkLayout;
import worldofcake.bridge.GbloinkHarness;
import generated.gbloink.GbloinkCompositionGenerated;
import worldofcake.web.IWebWorld;
import worldofcake.web.WebSupport;
import worldofcake.web.ui.WebPanelView;

typedef GbloinkSnapshot = {
    time:Float, revision:Int, paused:Bool, muted:Bool,
    balls:Array<{x:Float, y:Float, rad:Float, colour:Int, channel:Int}>,
    blocks:Array<{id:Int, left:Float, top:Float, right:Float, bottom:Float, colour:Int}>,
    cues:Array<{serial:Int, time:Float, x:Float, y:Float, velocity:Int, colour:Int, kind:Int, blockId:Int}>,
    collisionEpoch:Int,
    outputs:Array<Float>,
    /** Display widgets' data (`WebSupport.displays`), in display-index order. */
    displays:Array<Dynamic>
};

/**
    Gbloink for the web target: one model, driven by the host page.
    JS: `const gb = new WoC.Gbloink(seed?)`, then `gb.advanceTime(dt)`,
    `gb.drainEvents()`, `gb.snapshot()`, `gb.click(x, y)` (play-area coordinates,
    0..width × 0..height). `new WoC.Panel(element, gb)` shows its panel.
**/
@:expose("WoC.Gbloink")
class GbloinkWeb extends GbloinkHarness implements IWebWorld {
    public var width(default, null):Float;
    public var height(default, null):Float;

    public function new(?seed:Int) {
        width = GbloinkLayout.LOCAL_WIDTH;
        height = GbloinkLayout.LOCAL_HEIGHT;
        super(width, height, seed == null ? WebSupport.randomSeed() : seed);
    }

    public function drainEvents():Array<WebEvent> return WebSupport.drain(sequencer);

    public function outputs():Array<Float> return WebSupport.outputs(sequencer);

    public function outputIds():Array<String> return WebSupport.outputIds(sequencer);

    public function ballCount():Int return instance == null ? 0 : instance.balls.length;

    /** MIDI channel ball `i` plays on; `wocline(gb, i)` selects notes by it. */
    public function ballChannel(i:Int):Int {
        return instance == null || i < 0 || i >= instance.balls.length ? 0 : instance.balls[i].channel;
    }

    /** Model-owned value shown by panel control `uid`, or null. */
    public function controlValue(uid:Int):Null<Float> return instance == null ? null : instance.controlValue(uid);

    public function buttonPressed(uid:Int):Void if (instance != null) instance.buttonPressed(uid);

    /** Everything a renderer needs to draw the world at this moment, as plain data. */
    public function createView():WebPanelView {
        var view = new GbloinkWebView(instance);
        view.components = GbloinkCompositionGenerated.build(instance,
            WebSupport.identityMapper(view.panelWidth, view.panelHeight), view);
        return view;
    }

    public function snapshot():GbloinkSnapshot {
        if (instance == null) return null;
        return {
            time: logicalTime(),
            revision: stateRevision(),
            paused: paused(),
            muted: muted(),
            balls: [for (b in instance.balls) {
                x: b.pos.x, y: b.pos.y, rad: b.rad, colour: b.colour, channel: b.channel
            }],
            blocks: [for (b in instance.blocks) {
                id: b.id, left: b.bounds.left, top: b.bounds.top,
                right: b.bounds.right, bottom: b.bounds.bottom, colour: b.colour
            }],
            cues: [for (c in instance.collisionCues) {
                serial: c.serial, time: c.time, x: c.x, y: c.y, velocity: c.velocity,
                colour: c.colour, kind: c.kind, blockId: c.blockId
            }],
            collisionEpoch: instance.collisionEpoch,
            outputs: outputs(),
            displays: WebSupport.displays(sequencer)
        };
    }
}
