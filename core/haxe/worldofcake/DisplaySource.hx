package worldofcake;

/**
    Something the model keeps only so a panel can show it: a display widget's data.
    Apps declare their display sources in EDN (as display components, e.g.
    `:pitch-class-wheel`); the generated control-ids class builds them and the app
    passes them to `SequencerCore.declareDisplaySources`. The core feeds them what
    the model plays (`observeNote`), so apps need no code of their own.

    Display sources are presentation state: not saved with the model, not musical
    output. A host reads `data(time)`, plain data a widget draws, either live or
    captured in a snapshot (so a renderer can show the world at another moment).
**/
class DisplaySource {
    /** The EDN component id of the display. */
    public var id(default, null):String;

    public function new(id:String) {
        this.id = id;
    }

    /** A note the model played (only notes that were actually output: not while muted or paused). */
    public function observeNote(time:Float, channel:Int, note:Int, velocity:Int):Void {}

    /** Model time jumped back by `offset` seconds (transport reset): keep the history, move its timestamps. */
    public function shiftTime(offset:Float):Void {}

    /** Forget everything observed. */
    public function clear():Void {}

    /** The display's data at model time `time`, as plain data (anonymous structures, arrays, numbers). */
    public function data(time:Float):Dynamic {
        return null;
    }
}
