package worldofcake.web.ui;

/**
    Text drawn on the canvas that the panel can edit with a real text field placed over it
    (`WebPanelView.editText`): a `TextInput`, or a curve editor's formula.
**/
interface ITextEditable {
    /** True while a text field is open over it. */
    var editing:Bool;
    /** Where the field goes, in panel space. */
    function fieldRect():{x:Float, y:Float, width:Float, height:Float};
    /** The text the field starts with. */
    function getText():String;
    /** The edited text (only called when it changed). */
    function submit(value:String):Void;
    /** True for code-like text (a formula), shown in a monospace font. */
    function monospace():Bool;
}
