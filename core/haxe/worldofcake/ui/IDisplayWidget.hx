package worldofcake.ui;

/**
    A display widget: no input, it draws data the model keeps for it (a
    `worldofcake.DisplaySource`). Views collect them with `addDisplay`, and the
    app refreshes them every frame (`ControlValueViewBase.refreshDisplays`).
**/
interface IDisplayWidget {
    /** Read the source's current data and redraw. */
    function refresh():Void;
}
