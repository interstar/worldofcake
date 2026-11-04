package worldofcake.audio;

/** Producer-side RGBA8 buffer. One control-thread writer; a native audio
    consumer acquires immutable frames independently. Never serialize pointers. */
interface ISharedPixelBuffer {
    var width(default, null):Int;
    var height(default, null):Int;
    function setRgba(x:Int, y:Int, rgba:Int):Void;
    function copyRgba(bytes:haxe.io.Bytes):Void;
    function publish(timeSeconds:Float, epoch:Int = 0):Void;
}
