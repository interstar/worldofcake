package kdiagram.web;

import generated.kdiagram.KDiagramLayoutGenerated;
import js.html.CanvasRenderingContext2D;
import worldofcake.web.ui.Paint;
import worldofcake.web.ui.PlayArea;
import worldofcake.web.ui.SemanticSelect;
import worldofcake.web.ui.WebPanelView;
import kdiagram.web.KDiagramWeb.KDiagramSnapshot;

/** K-Diagram's web panel (port of `KDiagramView`): the network on paper, with the three cursors. */
class KDiagramWebView extends WebPanelView {
    static inline var PAPER:Int = 0xF6F3EA;
    static inline var NODE:Int = 0x292722;
    static inline var ARC:Int = 0x35332E;
    static inline var NETWORK:Int = 0xA7A298;
    static inline var SELECTED_RING:Int = 0x292722;

    var sequencer:KDiagramSequencer;
    var channelSelect:SemanticSelect;
    var cursorSelect:SemanticSelect;
    var scaleSelect:SemanticSelect;

    public function new(sequencer:KDiagramSequencer) {
        super(KDiagramLayoutGenerated.PANEL_WIDTH, KDiagramLayoutGenerated.PANEL_HEIGHT);
        this.sequencer = sequencer;
    }

    public function setChannelSelect(select:SemanticSelect):Void {
        channelSelect = select;
        addChild(select);
    }

    public function setCursorSelect(select:SemanticSelect):Void {
        cursorSelect = select;
        addChild(select);
    }

    public function setScaleSelect(select:SemanticSelect):Void {
        scaleSelect = select;
        addChild(select);
    }

    override public function setSemanticSelect(select:SemanticSelect):Void setCursorSelect(select);

    override function sync():Void {
        if (cursorSelect != null) cursorSelect.setSelectedIndex(sequencer.getSelectedCursorIndex());
        if (scaleSelect != null) scaleSelect.setSelectedIndex(sequencer.getScaleIndex());
        if (channelSelect != null) channelSelect.setSelectedIndex(sequencer.getBaseMidiChannel() - 1);
    }

    override function modelValue(uid:Int):Null<Float> {
        if (KDiagramSequencer.isSpeedUid(uid)) return sequencer.getCursorSpeed(KDiagramSequencer.SPEED_UIDS.indexOf(uid));
        if (uid == KDiagramSequencer.NOTE_LENGTH_UID) return sequencer.getNoteLength();
        return null;
    }

    override function drawPlayArea(ctx:CanvasRenderingContext2D, snapshot:Dynamic, area:PlayArea):Void {
        var snap:KDiagramSnapshot = snapshot;
        Paint.fillRoundRect(ctx, 0, 0, area.width, area.height, Paint.CORNER * 1.5, PAPER);

        var centre = area.localToArea(0, 0);
        ctx.lineWidth = 1;
        ctx.strokeStyle = Paint.css(NETWORK);
        Paint.circle(ctx, centre.x, centre.y, area.localLength(snap.radius));
        ctx.stroke();

        // Connections first, under the paper-filled symbols.
        ctx.strokeStyle = Paint.css(ARC);
        ctx.beginPath();
        for (node in snap.nodes) for (dest in node.arcs) {
            if (dest < 0 || dest >= snap.nodes.length) continue;
            var from = area.localToArea(node.x, node.y), to = area.localToArea(snap.nodes[dest].x, snap.nodes[dest].y);
            ctx.moveTo(from.x, from.y);
            ctx.lineTo(to.x, to.y);
        }
        ctx.stroke();

        var r = area.localLength(Node.HIT_RADIUS);
        ctx.lineWidth = 1.3;
        ctx.lineJoin = "miter";
        for (node in snap.nodes) {
            var p = area.localToArea(node.x, node.y);
            var x = p.x, y = p.y;
            ctx.beginPath();
            switch (node.type) {
                case 3: // terminus
                    ctx.moveTo(x - r * 1.35, y);
                    ctx.lineTo(x, y - r * 0.65);
                    ctx.lineTo(x + r * 1.35, y);
                    ctx.lineTo(x, y + r * 0.65);
                    ctx.closePath();
                case 2: // square
                    ctx.rect(x - r, y - r, r * 2, r * 2);
                case 1: // triangle
                    ctx.moveTo(x, y - r);
                    ctx.lineTo(x + r, y + r);
                    ctx.lineTo(x - r, y + r);
                    ctx.closePath();
                default:
                    ctx.arc(x, y, r, 0, Math.PI * 2);
            }
            ctx.fillStyle = Paint.css(PAPER);
            ctx.fill();
            ctx.strokeStyle = Paint.css(NODE);
            ctx.stroke();
        }

        for (i in 0...snap.cursors.length) {
            var cursor = snap.cursors[i];
            var p = area.localToArea(cursor.x, cursor.y);
            if (cursor.moving) {
                var t = area.localToArea(cursor.targetX, cursor.targetY);
                ctx.lineWidth = 1;
                ctx.strokeStyle = Paint.css(cursor.colour);
                ctx.beginPath();
                ctx.moveTo(p.x, p.y);
                ctx.lineTo(t.x, t.y);
                ctx.stroke();
            }
            var size = i == snap.selected ? 5 : 4;
            Paint.circle(ctx, p.x, p.y, size);
            ctx.fillStyle = Paint.css(cursor.colour);
            ctx.fill();
            if (i == snap.selected) {
                ctx.lineWidth = 2;
                ctx.strokeStyle = Paint.css(SELECTED_RING);
                Paint.circle(ctx, p.x, p.y, size + 3);
                ctx.stroke();
            }
        }
    }
}
