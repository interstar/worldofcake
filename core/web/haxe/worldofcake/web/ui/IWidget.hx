package worldofcake.web.ui;

import js.html.CanvasRenderingContext2D;

/** Something a web panel draws. Coordinates are panel space; the panel scales the canvas. */
interface IWidget {
    function draw(ctx:CanvasRenderingContext2D):Void;
}
