package worldofcake.web.ui;

/** A value control (knob, slider) whose shown value can come from the model. */
interface IValueWidget extends IWidget extends worldofcake.ui.IComponent {
    /** Model-owned value for a control UID, or null to keep the control's own value. Set by the view. */
    var valueSource:Int->Null<Float>;
    function setValue(value:Float):Void;
}
