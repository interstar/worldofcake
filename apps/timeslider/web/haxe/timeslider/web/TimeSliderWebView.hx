package timeslider.web;

import generated.timeslider.TimeSliderCompositionGenerated;
import generated.timeslider.TimeSliderLayoutGenerated;
import generated.timeslider.TimeSliderTracksGenerated;
import js.html.CanvasRenderingContext2D;
import worldofcake.web.ui.CurveButton;
import worldofcake.web.ui.Paint;
import worldofcake.web.ui.SemanticSelect;
import worldofcake.web.ui.TextInput;
import worldofcake.web.ui.WebPanelView;
import timeslider.web.TimeSliderWeb.TimeSliderSnapshot;

/** TimeSliders' web panel (port of `TimeSliderView`): one dark lane per slider, filled to its value, target marked. */
class TimeSliderWebView extends WebPanelView {
    public static inline var LANE_COLOUR:Int = 0x13161C;
    public static inline var FILL_ALPHA:Float = 0.35;
    public static inline var TARGET_COLOUR:Int = 0xFFFFFF;

    var engine:TimeSliderSequencer;
    var channelSelects:Array<SemanticSelect> = [];
    var ccSelects:Array<SemanticSelect> = [];
    var labelInputs:Array<TextInput> = [];

    public function new(engine:TimeSliderSequencer) {
        super(TimeSliderLayoutGenerated.PANEL_WIDTH, TimeSliderLayoutGenerated.PANEL_HEIGHT);
        this.engine = engine;
    }

    public function addChannelSelect(select:SemanticSelect):Void {
        channelSelects.push(select);
        addChild(select);
    }

    public function addCcSelect(select:SemanticSelect):Void {
        ccSelects.push(select);
        addChild(select);
    }

    /** Each lane's curve button (it follows the model's curve itself as the panel redraws). */
    public function addCurveButton(button:CurveButton):Void addChild(button);

    public function addLabelInput(input:TextInput):Void {
        labelInputs.push(input);
        addChild(input);
    }

    override function sync():Void {
        for (i in 0...engine.laneCount()) {
            if (i < channelSelects.length) channelSelects[i].setSelectedIndex(engine.getChannel(i) - 1);
            if (i < ccSelects.length) ccSelects[i].setSelectedIndex(engine.getCcNumber(i));
            if (i < labelInputs.length && !labelInputs[i].editing) labelInputs[i].setText(engine.getLabel(i));
        }
    }

    override function drawOverlay(ctx:CanvasRenderingContext2D, snapshot:Dynamic):Void {
        var snap:TimeSliderSnapshot = snapshot;
        var rects = TimeSliderCompositionGenerated.TRACK_RECTS;
        var colours = TimeSliderTracksGenerated.TRACK_COLOURS;
        for (i in 0...Std.int(Math.min(snap.sliders.length, rects.length))) {
            var slider = snap.sliders[i];
            var colour = colours[i % colours.length];
            var left = rects[i][0], top = rects[i][1], width = rects[i][2], height = rects[i][3];
            var valueY = top + (1 - slider.value) * height;
            var targetY = top + (1 - slider.target) * height;

            ctx.save();
            Paint.roundRect(ctx, left, top, width, height, Paint.CORNER * 1.5);
            ctx.fillStyle = Paint.css(LANE_COLOUR);
            ctx.fill();
            ctx.clip();
            ctx.fillStyle = Paint.css(colour, FILL_ALPHA);
            ctx.fillRect(left, valueY, width, top + height - valueY);
            ctx.lineWidth = 2;
            ctx.strokeStyle = Paint.css(colour);
            ctx.beginPath();
            ctx.moveTo(left, valueY);
            ctx.lineTo(left + width, valueY);
            ctx.stroke();
            if (slider.moving) {
                ctx.lineWidth = 1;
                ctx.strokeStyle = Paint.css(TARGET_COLOUR, 0.7);
                ctx.beginPath();
                ctx.moveTo(left, targetY);
                ctx.lineTo(left + width, targetY);
                ctx.stroke();
            }
            ctx.restore();
        }
    }
}
