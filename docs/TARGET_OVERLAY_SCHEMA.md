# Target Overlay Schema (draft for generator v2)

> Status: **design draft**. Not implemented. The current generator is v1 (see
> `SCHEMA_V2_MIGRATION.md` for what has to change). This document is the *target*
> shape; the code and EDN in the repo still follow v1.

## 1. The principle

> **`app.edn` says *what the app is* in host-neutral terms. A `<target>.edn` says
> *how one host interprets it*.** The generator is a set of *interpreters* keyed by
> target. Adding a target = adding an interpreter, never editing an app.

`app.edn` is the *term*; each target is an *interpretation* of that term. This is
the "object algebra / tagless-final" resolution to the expression problem the repo
layout faces: apps (types) and targets/concerns (operations) are *both* open axes,
so neither may be the dominant hand-written grouping. The only hand-written code is
a row per app (its musical core) and a column per target (its interpreter); the
`app × target` product is generated.

## 2. What already exists

The generator already contains most of the overlay machinery. In
`worldofcake/laylagen/targets.clj`:

- **`:extends` chains** (`overlay-chain`): a target's overlay can extend another
  (today `juce.edn` is `{:extends :openfl}`), with cycle detection.
- **Deep merge** (`deep-merge`): maps merge recursively; `nil` removes a key;
  scalars/vectors replace.
- **Repetition** (`expand-repeats`): `:repeat :lanes` expands one copy per model
  lane, with `{n}` string substitution and `[:palette :lanes]` colour cycling.
- **Model references** (`resolve-model-refs`): a component value `[:model k]`
  resolves to the model's `k`.

Because resolution is a *generic* deep-merge, new target keys flow through it for
free. What v2 adds is **semantics**: a clean app/target boundary, a declared
`:capabilities` set per target, and a `:mapping` vocabulary that turns each target
into an interpreter rather than a bag of ad-hoc keys.

## 3. App-facts vs target-facts

Classification of the keys in use today:

| Key | Home | Notes |
|---|---|---|
| `:application` — `id`, `package`, `generated-package`, `*-class`, `composition-kind` | **app** | identity + hand-written wiring points |
| `:application` — `slug`, `panel-svg`, `title` | **target** | Rack presentation (already supplied by `rack.edn`) |
| `:model` | **app** (canonical), target may *constrain* | e.g. TimeSlider `:lanes 8`, Rack constrains to 4 |
| `:sequencer` | **app** | musical behaviour parameters |
| `:palettes` | **app** | visual identity |
| `:components` — `kind/min/max/default/mapping/unit/choices/label/tooltip` | **app** | control *semantics* |
| `:components` — `colour` | **app** (overridable) | part of identity |
| `:components` — `view-hook/show-label/caption-position/font-size-mm/svg-label/presentation` | **target** | presentation |
| `:components` — `kind :box/:text/:title/:spacer` | **target** | layout, not semantics |
| `:outputs` — `id`, `label` | **app** | what the app produces |
| `:outputs` — `channel`, `cc` | **target** | *MIDI* transport — a host detail |
| `:geometry`, `:module`, `:patch-bay`, `:rack-components` | **target** | Rack host registration + presentation |
| `:generate-views` | **target** | capability flag |
| `:extends`, `:app`, `:target` | **target** | overlay mechanics |

The two genuine leaks to fix in v2:

1. **`channel` / `cc` inside `:outputs`** — MIDI routing lives in the app definition.
2. **Presentational `:box` / `:text` inside `app.edn` `:components`** — only
   `kdiagram` does this today; those boxes/headings are OpenFL/JUCE composition
   chrome, not app semantics.

## 4. v2 `app.edn` — target-agnostic

```clojure
;; apps/timeslider/app.edn
{:generator-version 2
 :application {:id "timeslider" :package "timeslider"
               :generated-package "generated.timeslider"
               :composition-kind :timeslider
               :sequencer-class "TimeSliderSequencer" :view-class "TimeSliderView"
               :composition-class "TimeSliderCompositionGenerated" :layout-class "TimeSliderLayoutGenerated"}
 :model {:lanes 8}                         ; canonical; a target may constrain
 :sequencer {:minimum-travel-time 120.0 :maximum-travel-time 0.5}
 :palettes {:lanes ["0xD4473D" "0x2F9A48" "0x3A74D0" "0xD9A02B" "0x8E5CC4" "0x2FA3A0" "0xE07A3A" "0xC75B8E"]}
 ;; Abstract outputs: identity + signal kind only. No channel/cc.
 :outputs [{:repeat :lanes :id "lane{n}" :label "Lane {n}" :signal :continuous}]
 :components
 {"lane{n}track"   {:repeat :lanes :kind :track :colour [:palette :lanes]
                    :channel-control "lane{n}channel" :cc-control "lane{n}cc" :label-control "lane{n}label"}
  "lane{n}channel" {:repeat :lanes :kind :select :label "Lane {n} MIDI channel" :default-index 0
                    :choice-range {:from 1 :to 16 :format "Ch %d"}}
  "lane{n}cc"      {:repeat :lanes :kind :select :label "Lane {n} CC number" :default-index :n
                    :choice-range {:from 0 :to 127 :format "CC %d"}}
  "reset" {:kind :button :label "Reset"}
  "pause" {:kind :toggle :label "Pause" :default false}}}
```

New: `:outputs` entries carry a **`:signal`** kind instead of MIDI routing:

| `:signal` | Meaning | Example mappings |
|---|---|---|
| `:continuous` | a 0..1 value | MIDI CC, CV, automation param |
| `:gate` | on/off with duration | note-on/off, gate CV, trigger |
| `:trigger` | a pulse | Rack trigger, MIDI note with fixed length |
| `:note` | pitch + gate | MIDI note, 1V/oct + gate CV |
| `:midi-note` | full MIDI note (pitch, velocity, channel) | MIDI only |

## 5. v2 target overlay — five sections

Every `<target>.edn` (and its `:extends` ancestors) provides five sections, plus
`extends`. The existing `:module`, `:rack-components`, `:patch-bay`, `:geometry`
fold into these uniformly, so the *next* target does not invent new top-level keys.

```clojure
;; apps/galileo/rack.edn  (reshaped)
{:target :rack
 :extends nil
 :capabilities {:cv true :gate true :midi false :automation false
                :touch false :audio false :pixels true :host-transport true}
 :host {:slug "Galileo" :plugin "WorldOfCake-Galileo"
        :panel {:width-mm 203.2 :height-mm 128.5 :fill "#f1efea"}}
 :geometry {:unit :mm :panel-width 203.2 :panel-height 128.5
            :outer-padding 4.0 :root-gap 2.0 :nested-gap 2.0}
 :presentation {:title "GLR : Galileo"
                :components {"scaleselect" {:kind :knob :show-label false}
                             "symmetry" {:caption-position :below :font-size-mm 2.0}}}
 :mapping {:outputs {"lane{n}" {:kind :cv :voltage-law :unipolar-10v
                                :cpp-id "CV_SLIDER{n}_OUTPUT" :repeat :lanes}}
           :patch-bay {...}}}
```

- **`:capabilities`** — what the host *can* do. The generator validates an app
  against this (an app emitting `:note` signals against a target that cannot render
  them is an explicit error, not a silent miss).
- **`:host`** — host registration: Rack slug/plugin/panel, VST3 id/format, Android
  package/permissions, browser-DAW manifest.
- **`:geometry`** — panel size and layout metrics in native units (`:mm`, `:px`, `:dp`).
- **`:presentation`** — target-native styling and per-component reinterpretation
  (a `:select` is a knob in Rack, a dropdown in OpenFL, a spinner on Android).
- **`:mapping`** — how abstract controls and outputs reach the host: knob → VST
  param / Rack param / automation param; `:continuous` output → MIDI CC / CV /
  automation / audio bus.

## 6. The plug-in mechanism

Adding a target must not touch existing apps. Three pieces, all in the generator:

1. **A target registry** — `target-id → backend`. Each backend declares (a) its
   capability set, (b) which `:mapping` keys it consumes, (c) a **default mapping
   strategy**.
2. **Default mapping strategy** — the load-bearing idea. For the common case a new
   target needs *zero* per-app files. The generator derives a working mapping from
   `app.edn` alone: every `:knob` → a host parameter; every `:continuous` output →
   a host parameter/bus; every `:button`/`:toggle` → a host button/momentary;
   every `:track`/`:play-area` → a host surface. A per-app `<target>.edn` appears
   only when the app needs a deviation.
3. **`:extends` chains** carry the rest — `android :extends :openfl` reuses OpenFL's
   pixel UI; the new target specifies only its deltas.

Result: `app.edn` and the existing target files are never edited to add a target.
The whole cost of a new target is one backend in the generator.

## 7. Worked examples

```clojure
;; apps/galileo/android.edn  (only if defaults aren't enough)
{:target :android
 :extends :openfl
 :capabilities {:touch true :audio true :midi false :cv false
                :automation false :host-transport false :pixels true}
 :geometry {:unit :dp :panel-width 1080 :panel-height 1920 :orientation :portrait}
 :host {:package "com.gilbertlister.worldofcake.galileo"
        :permissions ["android.permission.INTERNET"]}
 :mapping {:controls {"symmetry" {:kind :touch-slider :axis :vertical}}}}

;; apps/galileo/browserdaw.edn
{:target :browser-daw
 :extends :openfl
 :capabilities {:automation true :host-transport true :audio true
                :midi false :cv false :touch true :pixels true}
 :host {:manifest {:format "clap-web" :id "glr.galileo" :version "1.0.0"}}
 :mapping {:controls {"symmetry" {:kind :automation-param :id "symmetry"}}
           :outputs  {"lane{n}" {:kind :automation-param :id "lane{n}"}}}}
```

Both consume the same `app.edn` and leave `openfl.edn` / `juce.edn` / `rack.edn`
untouched.

## 8. Risks and limits

- **Keep the vocabulary small.** `:mapping` / `:signal` are a *closed, finite* set
  of keys per target, not an expression language — otherwise this rebuilds the
  inner-platform problem. If an app needs behaviour outside the vocabulary, that
  behaviour belongs in its hand-written Haxe core, not in EDN.
- **The `:model` override stays, but formalized.** App gives the canonical model; a
  target may *constrain* it (`:lanes 4` in Rack). Keep the existing warning: state
  is not portable across targets with different model shapes.
- **Layout is never app-facts.** `:box`/`:text`/`:spacer`/`:title` are
  target-presentation (Layla + `:presentation`). If an app wants "these three knobs
  form a *Harmonics* group", that is `:groups` (semantic structure), which targets
  render as a box, panel, or heading as they see fit.
- **Generator versioning.** `:generator-version` is validated (`core.clj`). v2 is a
  breaking change to the EDN and the generator together — see
  `SCHEMA_V2_MIGRATION.md` for the safe ordering.
