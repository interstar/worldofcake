package worldofcake.ui;

/**
    A component that can open a popup over the panel (e.g. a curve button's editor). While its
    popup is open the world sends it every press first, so controls under the popup don't react,
    and a press outside the popup can close it.
**/
interface IOverlayOwner {
    function hasOverlay():Bool;
}
