package worldofcake;

/** What a pitch-class wheel shows at one moment (`PitchClassProfile.data`). */
typedef PitchClassData = {
    /** How much each pitch class (0 = C .. 11 = B) was played recently, relative to the most played one (0..1). */
    var weights:Array<Float>;
    /** The last note played (MIDI number), or -1 if none yet. */
    var last:Int;
    /** Seconds since the last note (model time); 0 if none yet. */
    var age:Float;
}

/**
    Which pitch classes one MIDI channel has been playing: a count per pitch class
    that fades with a half-life in model seconds, so it follows the music as it
    changes. The fading is worked out when the profile is read, from the time of
    each pitch class's last note, so it costs nothing per model step and gives the
    same answer on every target. Read with `data(time)` (`PitchClassData`).
**/
class PitchClassProfile extends DisplaySource {
    public static var NAMES(default, never):Array<String> = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];
    public static inline var DEFAULT_HALF_LIFE:Float = 10.0;

    /** The MIDI channel (1..16) whose notes are counted. */
    public var channel(default, null):Int;
    /** Seconds for an unrepeated pitch class's weight to halve. */
    public var halfLife(default, null):Float;

    var counts:Array<Float>;
    var stamps:Array<Float>;
    var lastNote:Int = -1;
    var lastTime:Float = 0.0;

    public function new(id:String, channel:Int, halfLife:Float = DEFAULT_HALF_LIFE) {
        super(id);
        this.channel = channel;
        this.halfLife = halfLife > 0 ? halfLife : DEFAULT_HALF_LIFE;
        clear();
    }

    /** Name of a MIDI note's pitch class, e.g. 61 -> "C#". */
    public static function pitchClassName(note:Int):String {
        return note < 0 ? "" : NAMES[note % 12];
    }

    override public function clear():Void {
        counts = [for (_ in 0...12) 0.0];
        stamps = [for (_ in 0...12) 0.0];
        lastNote = -1;
        lastTime = 0.0;
    }

    override public function observeNote(time:Float, channel:Int, note:Int, velocity:Int):Void {
        if (channel != this.channel || note < 0 || velocity <= 0) return;
        var pc = note % 12;
        counts[pc] = countAt(pc, time) + 1.0;
        stamps[pc] = time;
        lastNote = note;
        lastTime = time;
    }

    override public function shiftTime(offset:Float):Void {
        for (pc in 0...12) stamps[pc] -= offset;
        lastTime -= offset;
    }

    /** Faded count of pitch class `pc` at `time` (not normalised). */
    public function countAt(pc:Int, time:Float):Float {
        var age = time - stamps[pc];
        return age <= 0 ? counts[pc] : counts[pc] * Math.pow(0.5, age / halfLife);
    }

    public function lastPlayed():Int return lastNote;

    override public function data(time:Float):PitchClassData {
        var raw = [for (pc in 0...12) countAt(pc, time)];
        var top = 0.0;
        for (v in raw) if (v > top) top = v;
        return {
            weights: [for (v in raw) top > 1e-9 ? v / top : 0.0],
            last: lastNote,
            age: lastNote < 0 ? 0.0 : Math.max(0.0, time - lastTime)
        };
    }
}
