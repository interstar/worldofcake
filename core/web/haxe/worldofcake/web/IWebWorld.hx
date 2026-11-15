package worldofcake.web;

import worldofcake.web.ui.WebPanelView;

/** A web-target world that can show a panel (`WoC.Panel`). */
interface IWebWorld {
    /** Build the app's panel view and widgets, wired to this world's model. */
    function createView():WebPanelView;
    /** The world now, as plain data (what the panel's play area draws by default). */
    function snapshot():Dynamic;
}
