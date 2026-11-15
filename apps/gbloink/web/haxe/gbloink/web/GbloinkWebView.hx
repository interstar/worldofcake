package gbloink.web;

import generated.gbloink.GbloinkLayoutGenerated;
import js.html.CanvasRenderingContext2D;
import worldofcake.web.ui.Paint;
import worldofcake.web.ui.PlayArea;
import worldofcake.web.ui.SemanticSelect;
import worldofcake.web.ui.WebPanelView;
import gbloink.web.GbloinkWeb.GbloinkSnapshot;

/**
    Gbloink's web panel (port of `GbloinkView` + `CollisionRippleView`): dark play
    area with fading ball trails, balls, blocks, block flashes and collision rings.
    Everything in the play area comes from the snapshot, with ripple ages measured
    in model time, so a replayed snapshot draws the same picture.
**/
class GbloinkWebView extends WebPanelView {
    public static inline var BACKGROUND:Int = 0x12141A;
    /** Seconds for a trail to fade to half strength (as the OpenFL GPU trails). */
    public var trailHalfLife:Float = 0.22;
    public var trailsEnabled:Bool = true;

    var sequencer:Gbloink;
    var scaleSelect:SemanticSelect;
    var trail:Array<{time:Float, balls:Array<{x:Float, y:Float}>}> = [];
    var trailRevision:Int = -1;

    public function new(sequencer:Gbloink) {
        super(GbloinkLayoutGenerated.PANEL_WIDTH, GbloinkLayoutGenerated.PANEL_HEIGHT);
        this.sequencer = sequencer;
    }

    override public function setSemanticSelect(select:SemanticSelect):Void {
        scaleSelect = select;
        super.setSemanticSelect(select);
    }

    override function sync():Void {
        if (scaleSelect != null) scaleSelect.setSelectedIndex(sequencer.getScaleIndex());
    }

    override function modelValue(uid:Int):Null<Float> {
        if (Gbloink.isSpeedUid(uid)) return sequencer.getBallSpeed(Gbloink.SPEED_UIDS.indexOf(uid));
        if (Gbloink.isNoteVelocityUid(uid)) return sequencer.getNoteVelocity(Gbloink.NOTE_VELOCITY_UIDS.indexOf(uid));
        if (uid == Gbloink.NOTE_LENGTH_UID) return sequencer.getNoteLength();
        return null;
    }

    override function drawPlayArea(ctx:CanvasRenderingContext2D, snapshot:Dynamic, area:PlayArea):Void {
        var snap:GbloinkSnapshot = snapshot;
        ctx.fillStyle = Paint.css(BACKGROUND);
        ctx.fillRect(0, 0, area.width, area.height);
        // Local (model) space from here on: 0..700 × 0..500.
        ctx.scale(area.width / GbloinkLayout.LOCAL_WIDTH, area.height / GbloinkLayout.LOCAL_HEIGHT);
        if (trailsEnabled) drawTrails(ctx, snap);

        for (ball in snap.balls) {
            Paint.circle(ctx, ball.x, ball.y, ball.rad);
            ctx.fillStyle = Paint.css(ball.colour);
            ctx.fill();
        }
        for (block in snap.blocks) {
            ctx.fillStyle = Paint.css(block.colour, 200 / 255);
            ctx.fillRect(block.left, block.top, block.right - block.left, block.bottom - block.top);
        }
        if (!snap.muted) drawRipples(ctx, snap);
    }

    /**
        Trails: a short history of ball positions (one entry per drawn snapshot), redrawn
        each frame with each segment's alpha halving every `trailHalfLife` seconds of model
        time. Cleared when the world changes structurally or time runs backwards.
        (Fading a persistent canvas instead leaves faint permanent lines: 8-bit alpha
        stops decaying at small values.)
    **/
    function drawTrails(ctx:CanvasRenderingContext2D, snap:GbloinkSnapshot):Void {
        var last = trail.length > 0 ? trail[trail.length - 1] : null;
        if (snap.revision != trailRevision || (last != null && (snap.time < last.time || last.balls.length != snap.balls.length)))
            trail = [];
        trailRevision = snap.revision;
        if (trail.length == 0 || snap.time > trail[trail.length - 1].time)
            trail.push({time: snap.time, balls: [for (b in snap.balls) {x: b.x, y: b.y}]});
        var horizon = snap.time - trailHalfLife * 6;
        while (trail.length > 2 && trail[1].time < horizon) trail.shift();

        ctx.lineCap = "butt";
        for (j in 1...trail.length) {
            var a = trail[j - 1], b = trail[j];
            var alpha = 0.65 * Math.pow(0.5, (snap.time - b.time) / trailHalfLife);
            if (alpha < 0.01) continue;
            for (i in 0...snap.balls.length) {
                var ball = snap.balls[i];
                ctx.strokeStyle = Paint.css(ball.colour, alpha);
                ctx.lineWidth = ball.rad * 2;
                ctx.beginPath();
                ctx.moveTo(a.balls[i].x, a.balls[i].y);
                ctx.lineTo(b.balls[i].x, b.balls[i].y);
                ctx.stroke();
            }
        }
    }

    /** Block flashes and expanding rings for recent note-producing impacts (as CollisionRippleView). */
    function drawRipples(ctx:CanvasRenderingContext2D, snap:GbloinkSnapshot):Void {
        for (block in snap.blocks) {
            var boost = 0.0;
            for (cue in snap.cues) if (cue.blockId == block.id) {
                var age = snap.time - cue.time;
                boost = Math.max(boost, Math.min(1, Math.max(0, (1.8 - age) / 0.3)));
            }
            if (boost <= 0) continue;
            ctx.fillStyle = Paint.css(block.colour, boost);
            ctx.fillRect(block.left, block.top, block.right - block.left, block.bottom - block.top);
        }
        for (cue in snap.cues) {
            var age = snap.time - cue.time;
            if (age < 0 || age >= (cue.kind == 1 ? 1.8 : 0.7)) continue;
            var pair = cue.kind == 2;
            var colour = cue.colour;
            if (pair) {
                var r = (colour >> 16) & 255, g = (colour >> 8) & 255, b = colour & 255;
                colour = (Std.int(r + (255 - r) * 0.25) << 16) | (Std.int(g + (255 - g) * 0.25) << 8) | Std.int(b + (255 - b) * 0.25);
            }
            for (ring in 0...3) {
                var phase = (age - ring * 0.064) / 0.56;
                if (phase <= 0 || phase >= 1) continue;
                ctx.lineWidth = pair ? 2.4 : 2;
                ctx.strokeStyle = Paint.css(colour, (pair ? 0.9 : 0.65) * Math.min(1, (1 - phase) * 2.5));
                Paint.circle(ctx, cue.x, cue.y, 96 * cue.velocity / 127 * phase);
                ctx.stroke();
            }
        }
    }
}
