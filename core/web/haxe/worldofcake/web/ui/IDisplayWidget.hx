package worldofcake.web.ui;

/**
    A display widget: no input, it draws data the model keeps for it (a
    `worldofcake.DisplaySource`). The view hands it its data each frame from the
    snapshot being drawn (`snapshot.displays[displayIndex]`), so it shows the same
    moment as the play area.
**/
interface IDisplayWidget extends IWidget {
    /** Index of its source in `ISequencer.getDisplaySources()` (and in a snapshot's `displays`). */
    var displayIndex(default, null):Int;
    /** The data to draw next (`DisplaySource.data`), or null for none. */
    function show(data:Dynamic):Void;
}
