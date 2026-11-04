package worldofcake.audio;

#if cpp
@:include("audio/PixelExchange.h")
@:native("worldofcake::audio::PixelExchange")
@:structAccess
extern class NativePixelExchange {
    @:native("new worldofcake::audio::PixelExchange")
    static function create(width:UInt, height:UInt):cpp.RawPointer<NativePixelExchange>;
    function writeData():cpp.RawPointer<cpp.UInt8>;
    function publish(timeSeconds:Float, epoch:cpp.UInt64):Void;
}
#end

/** Delegate for models that publish images. Native memory is explicitly owned;
    dispose only after native readers have stopped. Interpreter/JS storage is a
    test/preview implementation of the same writer contract, not a native ABI. */
@:headerCode('#include "audio/PixelExchange.h"')
@:buildXml('<files id="haxe"><compilerflag value="-I${WOC_NATIVE_INCLUDE}"/><compilerflag value="/std:c++17" if="windows"/><compilerflag value="-std=c++17" unless="windows"/></files>')
class SharedPixelBuffer implements ISharedPixelBuffer {
    public var width(default, null):Int;
    public var height(default, null):Int;
    public var generation(default, null):Int = 0;
    public var epoch(default, null):Int = 0;
    public var timeSeconds(default, null):Float = 0;
    var disposed:Bool = false;
    #if cpp
    var native:cpp.RawPointer<NativePixelExchange>;
    /** Borrowed by native runner; never delete or hand to a second consumer. */
    public function nativeHandle():cpp.RawPointer<NativePixelExchange> return native;
    #else
    var writing:haxe.io.Bytes;
    var published:haxe.io.Bytes;
    #end

    public function new(width:Int, height:Int) {
        if (width <= 0 || height <= 0 || width * 1.0 * height * 4 > 0x7FFFFFFF)
            throw "Invalid RGBA buffer dimensions";
        this.width=width; this.height=height;
        #if cpp
        native=NativePixelExchange.create(width,height);
        #else
        writing=haxe.io.Bytes.alloc(width*height*4);
        published=haxe.io.Bytes.alloc(width*height*4);
        #end
    }
    inline function check():Void if (disposed) throw "Pixel buffer disposed";
    public function setRgba(x:Int,y:Int,rgba:Int):Void {
        check();
        if (x<0 || y<0 || x>=width || y>=height) throw "Pixel out of bounds";
        var i=(y*width+x)*4;
        #if cpp
        var data=cpp.Pointer.fromRaw(native).ref.writeData();
        data[i]=rgba>>>24; data[i+1]=(rgba>>>16)&255;
        data[i+2]=(rgba>>>8)&255; data[i+3]=rgba&255;
        #else
        writing.set(i,rgba>>>24); writing.set(i+1,rgba>>>16);
        writing.set(i+2,rgba>>>8); writing.set(i+3,rgba);
        #end
    }
    public function copyRgba(bytes:haxe.io.Bytes):Void {
        check();
        if (bytes==null || bytes.length!=width*height*4) throw "RGBA byte length mismatch";
        #if cpp
        var data=cpp.Pointer.fromRaw(native).ref.writeData();
        for(i in 0...bytes.length) data[i]=bytes.get(i);
        #else
        writing.blit(0,bytes,0,bytes.length);
        #end
    }
    /** Each publication must supply a complete frame, not edits to the last frame. */
    public function publish(timeSeconds:Float,epoch:Int=0):Void {
        check();
        if (!Math.isFinite(timeSeconds) || timeSeconds<0 || epoch<0) throw "Invalid frame stamp";
        #if cpp
        cpp.Pointer.fromRaw(native).ref.publish(timeSeconds,cast epoch);
        #else
        published.blit(0,writing,0,writing.length);
        #end
        generation++; this.epoch=epoch; this.timeSeconds=timeSeconds;
    }
    #if !cpp
    public function copyPublished():haxe.io.Bytes {
        check(); return published.sub(0,published.length);
    }
    #end
    public function dispose():Void {
        if (disposed) return;
        #if cpp
        untyped __cpp__("delete {0}",native);
        native=null;
        #end
        disposed=true;
    }
}

