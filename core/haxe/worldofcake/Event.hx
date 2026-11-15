package worldofcake;

class Event {
    public var timestamp:Float;
    public var type:EventType;
    public var data1:Int;
    public var data2:Int;
    public var data3:Int;
    /**
        Length in seconds of the note a `NoteOn` starts, when the sequencer knows it
        at note-on time (set by `SequencerCore.emitNote`); 0 when unknown. The matching
        `NoteOff` is still emitted, so hosts that pair note-ons with note-offs can
        ignore this field. Hosts that schedule whole notes (e.g. Strudel) use it.
    **/
    public var duration:Float;

    public function new(timestamp:Float, type:EventType, data1:Int, data2:Int, data3:Int, duration:Float = 0.0) {
        this.timestamp = timestamp;
        this.type = type;
        this.data1 = data1;
        this.data2 = data2;
        this.data3 = data3;
        this.duration = duration;
    }
}
