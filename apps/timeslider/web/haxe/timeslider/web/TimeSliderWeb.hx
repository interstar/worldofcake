package timeslider.web;

import worldofcake.bridge.TimeSliderHarness;
import generated.timeslider.TimeSliderCompositionGenerated;
import worldofcake.LocalPoint;
import worldofcake.PanelPoint;
import worldofcake.ui.IComponent;
import worldofcake.web.IWebWorld;
import worldofcake.web.WebSupport;
import worldofcake.web.ui.PlayArea;
import worldofcake.web.ui.WebPanelView;

typedef TimeSliderSnapshot = {
    time:Float, revision:Int, paused:Bool, muted:Bool,
    /** `curve`: how the lane's value becomes its output (curve text); `curveError`: a mistake in the last text, "" when none. */
    sliders:Array<{value:Float, target:Float, moving:Bool, label:String, channel:Int, cc:Int, curve:String, curveError:String}>,
    outputs:Array<Float>,
    /** Display widgets' data (`WebSupport.displays`), in display-index order. */
    displays:Array<Dynamic>
};

/**
    TimeSliders for the web target: a controller whose `outputs()` are the lane
    values (0..1, one per lane). JS: `const ts = new WoC.TimeSlider()`.
    `click(uid, x, y)` takes a lane's own space (x 0..1, y 0 bottom .. 1 top).
    `submitText(curveUid, text)` sets a lane's curve (a mistake keeps the last good curve).
    `new WoC.Panel(element, ts)` shows its panel.
**/
@:expose("WoC.TimeSlider")
class TimeSliderWeb extends TimeSliderHarness implements IWebWorld {
    public function new() {
        super();
    }

    public function drainEvents():Array<WebEvent> return WebSupport.drain(sequencer);

    public function outputs():Array<Float> return WebSupport.outputs(sequencer);

    public function outputIds():Array<String> return WebSupport.outputIds(sequencer);

    public function controlValue(uid:Int):Null<Float> return instance == null ? null : instance.controlValue(uid);

    /** Lane components first (as TimeSliderWorld): each lane's own space is x 0..1, y 1 (top) .. 0 (bottom). */
    public function createView():WebPanelView {
        var view = new TimeSliderWebView(instance);
        var mapper = WebSupport.identityMapper(view.panelWidth, view.panelHeight);
        var components:Array<IComponent> = [];
        var rects = TimeSliderCompositionGenerated.TRACK_RECTS;
        for (i in 0...instance.laneCount()) {
            var r = rects[i];
            components.push(new PlayArea(TimeSliderSequencer.trackUid(i), new PanelPoint(r[0], r[1]), new PanelPoint(r[2], r[3]),
                mapper, new LocalPoint(0, 1), new LocalPoint(1, 0), instance));
        }
        for (c in TimeSliderCompositionGenerated.buildControls(instance, mapper, view)) components.push(c);
        view.components = components;
        return view;
    }

    public function snapshot():TimeSliderSnapshot {
        if (instance == null) return null;
        return {
            time: logicalTime(),
            revision: stateRevision(),
            paused: paused(),
            muted: muted(),
            sliders: [for (i in 0...sliderCount()) {
                value: sliderValue(i), target: sliderTarget(i), moving: sliderMoving(i),
                label: sliderLabel(i), channel: sliderChannel(i), cc: sliderCcNumber(i),
                curve: sliderCurveText(i), curveError: sliderCurveError(i)
            }],
            outputs: outputs(),
            displays: WebSupport.displays(sequencer)
        };
    }
}
