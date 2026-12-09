# TimeSlider app definition

`app.edn` owns the model: lanes whose values run from 0 (bottom) to 1 (top), the travel-time
range, the lane colour palette (red, green, blue first) and the per-lane controls (label,
MIDI channel, CC number), all declared once with `:repeat :lanes`. Each lane is also a control
output (`:outputs`), so hosts present it as a MIDI CC, a VST parameter and Rack CV.

The lane count is the one model difference between targets: `openfl.edn` sets 8 lanes and owns
the desktop panel; `juce.edn` inherits it, so the VST is the OpenFL panel. `rack.edn`/`rack.layla`
own the Rack panel with 4 lanes and `:generate-views false`: the generator writes the model code,
the panel SVG (text outlined to paths) and the widget positions.

Each lane has a curve: its output is its value through the curve (text in `x`, e.g. `1 - x`,
`pow(x, 2)` or `interp((0,0) (0.5,0.8) (1,1))`; empty is straight). The curve button under each
lane opens the curve editor (OpenFL, VST, web; Rack: click the curve strip or right-click the lane).
A formula with a mistake keeps the last good curve playing. Curves are saved with the state (v6).

The model never sees a layout: it takes its lane count, track IDs and colours from the generated
`TimeSliderTracksGenerated`. Persisted state stores lanes by index, so a patch saved with more
lanes than a target has keeps its first lanes.

Target differences:
- Rack lanes are CV, not MIDI: `rack.edn` removes the channel and CC selectors; each lane keeps
  its label.
- Rack's old Display-rate parameter stays configured for saved patches but has no knob.

Generate before building: `./generate.ps1 -App timeslider -Target all`.
