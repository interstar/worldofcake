# Pop-ups

A pop-up is a small panel that a control opens over the main panel: TimeSlider's curve
editor is the first. This document says how an app describes one and what the generator makes
from it. The general rules of app description are in [WRITING_WOC_APPS.md](WRITING_WOC_APPS.md).

## The idea

- **The layout of a pop-up is a Layla page.** Layla already has named pages
  (`{main: [...] curveeditor: [...]}`), each a root layout with its own geometry, which is what
  a pop-up is. Layla itself is not changed and knows nothing about pop-ups.
- **What a page means is in the EDN**, as for everything else: which control opens it, what
  kind of pop-up it is, its size, how a target presents it.
- **Shared pop-ups live once, in core.** The curve editor belongs to no app. Its page is in
  `core/popups/popups.layla` and its configuration in `core/popups/popups.edn`. Any app can
  open it, and an app may override it.
- **A pop-up is a template.** Eight lanes open the same curve editor, each about its own curve.
  The generator emits the pop-up once; the control that opens it is its subject at run time.

## Describing a pop-up

### The page

In a Layla pages document the **first page is the main panel**; every other page is a pop-up.
An app with no pop-ups of its own keeps a plain (single-layout) Layla file.

```layla
{
  main: [ ... the panel ... ]
  presetbrowser: [ ... ]
}
```

The core library is a pages document too, holding only pop-ups:

```layla
{
  curveeditor: [
    <title/popuptitle(344) close/closebox(20)>(20)
    <graph/curvegraph(220) presets/curvepresets(144)>(220)
    formula/curveformula(26)
    message/popupmessage(18)
  ]
}
```

### The configuration

Pop-ups are configured under `:pages`, by page name. A page has its own `:geometry` (as a
panel has; its rectangles are relative to the pop-up's top-left corner) and its own
`:components`, one per leaf. These are the pop-up's **parts**: they are not controls and get
no control IDs; what they show and change is the opener's.

```clojure
:pages
{"curveeditor"
 {:kind :curve-editor            ; which pop-up widget implements it
  :presentation :popup           ; how a target shows it (see below)
  :geometry {:panel-width 400.0 :panel-height 332.0
             :outer-padding 12.0 :root-gap 8.0 :nested-gap 12.0}
  :components {"title" {:kind :popup-title}
               "close" {:kind :close-box}
               "graph" {:kind :curve-graph}
               "presets" {:kind :curve-presets}
               "formula" {:kind :curve-formula}
               "message" {:kind :popup-message}}}}
```

A control opens a page with `:opens`:

```clojure
"lane{n}curve" {:repeat :lanes :kind :curve-button :opens "curveeditor" ...}
```

### Resolution

For each target the generator (`targets/resolve-target`) takes the core library's `:pages` and
deep-merges the app's (resolved) `:pages` over them, as target overlays merge over `app.edn`. A page layout in the
app's Layla replaces a library page of the same name. So an app can resize the curve editor in
its EDN, or give it a different layout, without copying anything else.

Only pages some control `:opens` are generated: an app that opens no curve editor gets none.

### Checks

The generator refuses:

- an `:opens` naming a page with no layout or no configuration;
- an opener whose kind needs a different pop-up kind (`:curve-button` opens a `:curve-editor`);
- a page part with no component configuration, or a configured part the page doesn't have;
- a pop-up missing a part its kind needs (a `:curve-editor` needs one each of
  `:popup-title :close-box :curve-graph :curve-presets :curve-formula :popup-message`);
- an app page that no control opens.

The generator code is `resolve-popups` in `laylagen/src/worldofcake/laylagen/core.clj`; its
tests are in `laylagen/test/worldofcake/laylagen/core_test.clj` (`library-popups`,
`app-pages-and-overrides`, `popup-checks`, `model-only-targets-get-popups`).

## What is generated

- **Haxe:** `<App>PopupsGenerated`, one `worldofcake.PopupLayout` per opened page (name, kind,
  size and parts with their rectangles). The composition passes it to the opener, e.g.
  `new CurveButton(..., Popups.CURVEEDITOR)`. OpenFL and web share it.
- **C++:** in `<App>ControlMetadataGenerated.h`, one `worldofcake::popup::Layout` per opened
  page (types in `core/native/WorldOfCakePopupLayout.h`, no JUCE or Rack dependency), and a
  pointer to it from each opener's metadata (`CurveButton::popup`). JUCE and Rack both read it.
  Model-only targets (Rack) get it too: pop-up pages don't depend on the panel layout.

## What stays hand-written

The widget that implements a pop-up kind, once per platform, as for any other widget kind.
It finds its parts **by kind** (`popup.part("curve-graph")`), so it works with any layout that
has them. For the curve editor:

- `worldofcake.curve.CurveEditorModel` holds the behaviour (hit testing, point dragging,
  presets, the formula) and takes its rectangles from the `PopupLayout`. The OpenFL and web
  `CurveEditor`s only draw it. Inside a list part (the presets) the rows are the widget's own.
- `jucehost::CurveEditorPanel` (`core/juce/common/WocJuceCurveWidgets.h`) lays out its JUCE
  components from the `popup::Layout`. Its callout closes on a click outside, so it draws no
  close box.
- Rack's curve menu (`core/rack/common/WocRackCurveMenu.hpp`) builds its items from the parts in
  page order (see presentations).

`IOverlayOwner` (`core/haxe/worldofcake/ui/IOverlayOwner.hx`) is the shared OpenFL/web rule
for any open pop-up: while it is open it takes every press first, and a press outside closes it.

## Presentations

`:presentation` says how a target shows a page; target overlays may change it.

| presentation | targets | how |
| --- | --- | --- |
| `:popup` (default) | OpenFL, web, JUCE | A floating panel of the page's size. OpenFL/web place it next to the opener, inside the panel (`PopupLayout.place`); JUCE puts it in a `CallOutBox` pointing at the opener. |
| `:menu` | Rack | A context menu: Rack modules don't float panels. Parts become menu items in page order; parts with no menu form (`:close-box`, `:curve-graph`) are left out. |

`apps/timeslider/rack.edn` sets `:pages {"curveeditor" {:presentation :menu}}`.

## Not yet

- A pop-up kind made only of standard parts (text fields, selects, buttons bound to the model),
  needing no hand-written widget at all. The first pop-up kinds will show which parts recur.
- Pop-ups opening pop-ups.
- The panel editor (`panel-editor/`) edits only the main panel; it neither shows nor checks
  pop-up pages. `./generate.sh` does the checks.
