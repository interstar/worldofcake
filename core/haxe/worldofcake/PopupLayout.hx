package worldofcake;

typedef PopupRect = {x:Float, y:Float, width:Float, height:Float};

/** One part of a pop-up: its name and kind in the page, and its rectangle relative to the pop-up. */
class PopupPart {
    public var name(default, null):String;
    public var kind(default, null):String;
    public var rect(default, null):PopupRect;

    public function new(name:String, kind:String, x:Float, y:Float, width:Float, height:Float) {
        this.name = name;
        this.kind = kind;
        rect = {x: x, y: y, width: width, height: height};
    }
}

/**
    A pop-up's layout, generated from a Layla page (docs/POPUPS.md): its size and parts. The
    widget implementing the pop-up finds its parts by kind, so any page that has them works.
    No OpenFL dependency: OpenFL, web and the headless tests share it.
**/
class PopupLayout {
    /** Space kept between a pop-up and the control that opened it. */
    public static inline var ANCHOR_GAP:Float = 4;

    public var name(default, null):String;
    public var kind(default, null):String;
    public var width(default, null):Float;
    public var height(default, null):Float;
    public var parts(default, null):Array<PopupPart>;

    public function new(name:String, kind:String, width:Float, height:Float, parts:Array<PopupPart>) {
        this.name = name;
        this.kind = kind;
        this.width = width;
        this.height = height;
        this.parts = parts;
    }

    /** The first part of this kind, relative to the pop-up. Throws when the page has none. */
    public function part(partKind:String):PopupRect {
        for (p in parts) if (p.kind == partKind) return p.rect;
        throw 'Pop-up $name has no $partKind part';
    }

    /** The first part of this kind, moved to a pop-up whose top-left corner is (x, y). */
    public function partAt(partKind:String, x:Float, y:Float):PopupRect {
        var r = part(partKind);
        return {x: x + r.x, y: y + r.y, width: r.width, height: r.height};
    }

    /**
        Where the pop-up goes for an opener at `anchor` (panel coordinates): above it when there
        is room, else below it; centred on it; kept inside a panel `panelWidth` x `panelHeight`.
    **/
    public function place(anchor:PopupRect, panelWidth:Float, panelHeight:Float):{x:Float, y:Float} {
        var x = anchor.x + anchor.width * 0.5 - width * 0.5;
        var y = anchor.y - height - ANCHOR_GAP;
        if (y < 0) y = anchor.y + anchor.height + ANCHOR_GAP;
        return {x: clamp(x, 0, Math.max(0, panelWidth - width)), y: clamp(y, 0, Math.max(0, panelHeight - height))};
    }

    static inline function clamp(v:Float, lo:Float, hi:Float):Float return v < lo ? lo : (v > hi ? hi : v);
}
