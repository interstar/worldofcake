package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;

/**
    Canvas2D drawing shared by the web widgets and views: the light panel chrome
    of the OpenFL widgets (`worldofcake.ui.Chrome`), colours as 0xRRGGBB ints,
    and the shared icon set (`worldofcake.ui.IconPainter`'s op list).
**/
class Paint {
    public static inline var FACE:Int = 0xFFFFFF;
    public static inline var FACE_ACTIVE:Int = 0xE3E6EB;
    public static inline var FACE_PRESSED:Int = 0xD3D7DE;
    public static inline var BORDER:Int = 0xC9CDD4;
    public static inline var BORDER_ACTIVE:Int = 0x8A93A3;
    public static inline var TEXT:Int = 0x3A3F48;
    public static inline var TRACK:Int = 0xD3D6DC;
    public static inline var CORNER:Float = 8;
    public static inline var FONT:String = "-apple-system, 'Segoe UI', Helvetica, Arial, sans-serif";

    /** CSS colour for 0xRRGGBB and an alpha. */
    public static function css(colour:Int, alpha:Float = 1.0):String {
        return 'rgba(${(colour >> 16) & 255},${(colour >> 8) & 255},${colour & 255},$alpha)';
    }

    /** Rounded rectangle path. `corner` is OpenFL's ellipse size (diameter), as in drawRoundRect. */
    public static function roundRect(ctx:CanvasRenderingContext2D, x:Float, y:Float, w:Float, h:Float, corner:Float):Void {
        var r = Math.max(0, Math.min(corner * 0.5, Math.min(w, h) * 0.5));
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.lineTo(x + w - r, y);
        ctx.arcTo(x + w, y, x + w, y + r, r);
        ctx.lineTo(x + w, y + h - r);
        ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
        ctx.lineTo(x + r, y + h);
        ctx.arcTo(x, y + h, x, y + h - r, r);
        ctx.lineTo(x, y + r);
        ctx.arcTo(x, y, x + r, y, r);
        ctx.closePath();
    }

    public static function fillRoundRect(ctx:CanvasRenderingContext2D, x:Float, y:Float, w:Float, h:Float, corner:Float,
                                         fill:Int, fillAlpha:Float = 1.0, ?border:Null<Int>, borderAlpha:Float = 1.0, lineWidth:Float = 1.0):Void {
        roundRect(ctx, x, y, w, h, corner);
        if (fillAlpha > 0) {
            ctx.fillStyle = css(fill, fillAlpha);
            ctx.fill();
        }
        if (border != null && borderAlpha > 0) {
            ctx.lineWidth = lineWidth;
            ctx.strokeStyle = css(border, borderAlpha);
            ctx.stroke();
        }
    }

    public static function circle(ctx:CanvasRenderingContext2D, cx:Float, cy:Float, r:Float):Void {
        ctx.beginPath();
        ctx.arc(cx, cy, Math.max(0, r), 0, Math.PI * 2);
    }

    /** Rounded button face: `active` is a latched toggle, `pressed` a held button (as Chrome.drawFace). */
    public static function face(ctx:CanvasRenderingContext2D, x:Float, y:Float, w:Float, h:Float, active:Bool, pressed:Bool):Void {
        fillRoundRect(ctx, x + 0.5, y + 0.5, w - 1, h - 1, CORNER,
            pressed ? FACE_PRESSED : (active ? FACE_ACTIVE : FACE), 1.0, active ? BORDER_ACTIVE : BORDER);
    }

    /** Single line of text, centred (or left/right aligned) in a box, vertically centred. */
    public static function text(ctx:CanvasRenderingContext2D, s:String, x:Float, y:Float, w:Float, h:Float,
                                colour:Int, size:Float = 12, bold:Bool = false, align:String = "center"):Void {
        if (s == null || s == "") return;
        ctx.save();
        ctx.beginPath();
        ctx.rect(x, y, w, h);
        ctx.clip();
        ctx.font = (bold ? "bold " : "") + size + "px " + FONT;
        ctx.fillStyle = css(colour);
        ctx.textBaseline = "middle";
        ctx.textAlign = cast align;
        var tx = align == "center" ? x + w * 0.5 : (align == "right" ? x + w : x);
        ctx.fillText(s, tx, y + h * 0.5);
        ctx.restore();
    }

    /** The face's content: the icon when there is one, otherwise the text label (as Chrome.drawContent). */
    public static function content(ctx:CanvasRenderingContext2D, x:Float, y:Float, w:Float, h:Float,
                                   label:String, icon:Array<Float>, colour:Int):Void {
        if (icon != null) {
            var size = Math.min(w, h) * 0.55;
            drawIcon(ctx, icon, x + (w - size) * 0.5, y + (h - size) * 0.5, size, colour);
        } else {
            text(ctx, label, x, y, w, h, colour, 12, true);
        }
    }

    public static inline var ICON_BOX:Float = 16;
    public static inline var ICON_STROKE:Float = 1.6;

    /**
        Icon op list in a 16x16 box, drawn into a `size` square at (left, top):
        0 x y move · 1 x y line · 2 cx cy r start end arc (degrees, clockwise) · 3 cx cy r dot.
    **/
    public static function drawIcon(ctx:CanvasRenderingContext2D, ops:Array<Float>, left:Float, top:Float, size:Float, colour:Int):Void {
        var k = size / ICON_BOX;
        ctx.save();
        ctx.strokeStyle = css(colour);
        ctx.fillStyle = css(colour);
        ctx.lineWidth = ICON_STROKE * k;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        ctx.beginPath();
        var i = 0;
        while (i < ops.length) {
            switch (Std.int(ops[i])) {
                case 0:
                    ctx.moveTo(left + ops[i + 1] * k, top + ops[i + 2] * k);
                    i += 3;
                case 1:
                    ctx.lineTo(left + ops[i + 1] * k, top + ops[i + 2] * k);
                    i += 3;
                case 2:
                    var cx = left + ops[i + 1] * k, cy = top + ops[i + 2] * k, r = ops[i + 3] * k;
                    var a0 = ops[i + 4] * Math.PI / 180, a1 = ops[i + 5] * Math.PI / 180;
                    ctx.moveTo(cx + r * Math.cos(a0), cy + r * Math.sin(a0));
                    ctx.arc(cx, cy, r, a0, a1, a1 < a0);
                    i += 6;
                case 3:
                    ctx.stroke();
                    circle(ctx, left + ops[i + 1] * k, top + ops[i + 2] * k, ops[i + 3] * k);
                    ctx.fill();
                    ctx.beginPath();
                    i += 4;
                default:
                    i = ops.length;
            }
        }
        ctx.stroke();
        ctx.restore();
    }
}
