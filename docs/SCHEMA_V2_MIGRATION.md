# Schema v1 → v2 migration

> Companion to `TARGET_OVERLAY_SCHEMA.md`. This is the *operational* checklist:
> what changes in each file, in what order, and which parts require generator work.
> Nothing here has been applied yet.

## 0. Scope and the key dependency

The generator source is part of this project — `laylagen/src/worldofcake/laylagen/`
(with tests in `laylagen/test/`). It is distributed as a prebuilt JAR
(`vendor/layla/worldofcake-laylagen.jar`) so consumers don't need Clojure; the JAR
is rebuilt locally by `laylagen/package-worldofcake-laylagen.sh` (which needs the
external Layla language source and the Maven deps). It is currently v1:

- `worldofcake/laylagen/core.clj` — `(def generator-version 1)`, and `validate-config`
  rejects any `:generator-version` other than that.
- `output-errors` requires every `:outputs` entry to have `:id`, `:channel 1..16`
  and `:cc 0..127`.
- `render-haxe-control-outputs` and `render-cpp-control-metadata-header` emit
  `ControlOutput(id, label, channel, cc)`.

**Consequence: the EDN cleanups in §2–§4 are breaking until the generator in §1
lands first.** Do not bump `:generator-version` to 2 or remove `channel`/`cc` while
the JAR is still v1 — every `generate.sh` run will fail. The rollout order is:

```
§1 generator v2  →  §2..§4 EDN changes (app by app)  →  §5 regenerate + verify
```

## 1. Step 0 — generator changes (in `laylagen/`, then rebuild the JAR)

All in the generator source; rebuild and re-commit the JAR + `.sha256` afterwards.

| File | Change |
|---|---|
| `core.clj` | `(def generator-version 2)` |
| `core.clj` `output-errors` | require `:id` + a valid `:signal`; drop the `:channel`/`:cc` requirement; validate signal kind against the target's `:capabilities` |
| `core.clj` `render-haxe-control-outputs` | emit from `:signal` + the target's `:mapping`, not hard-coded MIDI |
| `core.clj` `render-cpp-control-metadata-header` | `ControlOutput` loses `channel`/`ccNumber` (or gains a target-supplied routing struct); route from `:mapping` |
| `core.clj` `validate-config` | add capability/signal cross-check |
| `targets.clj` | (mostly nothing — deep-merge already passes `:capabilities`/`:host`/`:mapping`/`:presentation` through) |
| `main.clj` | add a per-target dispatch: `target-id → backend`, and a **default mapping strategy** so a new target renders a working app from `app.edn` alone |
| `targets.clj` `resolve-target` | read `:capabilities` and validate it is present for every target |

Also normalise the target id: `rack.edn` currently writes `:target :vcvrack` while
the CLI and file names use `rack`. Pick one (`:rack`) and make `:target` match the
overlay file name.

## 2. Cleanup A — `channel`/`cc` out of `:outputs`

Only two apps have `:outputs` with MIDI routing: **timeslider** and **kdiagram**.

### timeslider

`app.edn` — from:

```clojure
:outputs [{:repeat :lanes :id "lane{n}" :label "Lane {n}" :channel 1 :cc :n}]
```

to:

```clojure
:outputs [{:repeat :lanes :id "lane{n}" :label "Lane {n}" :signal :continuous}]
```

`openfl.edn` (and `juce.edn`, which `:extends` openfl) gain the MIDI mapping:

```clojure
:mapping {:outputs {"lane{n}" {:kind :midi-cc :channel 1 :cc :n :repeat :lanes}}}
```

`rack.edn` already maps these lanes as CV in `:patch-bay` (with `:voltage-law`), so
no change is needed there beyond the `:capabilities`/`:host` reshaping in §4.

### kdiagram

`app.edn` `:outputs` is six MIDI CCs:

```clojure
:outputs [{:id "red-x" :label "Red X" :channel 1 :cc 1} ...]
```

becomes six signal-typed outputs:

```clojure
:outputs [{:id "red-x" :label "Red X" :signal :continuous}
          {:id "red-y" :label "Red Y" :signal :continuous}
          ...]
```

and `openfl.edn`/`juce.edn` carry the MIDI routing. Note this exposes an existing
**target variance** that was previously hidden: Rack renders these cursors as
*gate / Y / X / note* (12 sockets in `:patch-bay`), OpenFL/JUCE render them as *six
MIDI CCs*. Moving routing into the target overlays makes that difference explicit,
which is exactly the point.

## 3. Cleanup B — presentational `:box`/`:text` out of `app.edn`

Only **kdiagram** does this. Its `app.edn` `:components` contains chrome:

```clojure
"blue"    {:kind :box}
"green"   {:kind :box}
"red"     {:kind :box}
"controls" {:kind :box}
"speed-heading"      {:kind :text :text "Speed"}
"note-length-heading" {:kind :text :text "Note length"}
```

These are OpenFL/JUCE composition boxes/headings. Move them to `openfl.edn`
(inherited by `juce.edn` via `:extends`), under `:presentation :components` (or,
if the semantic grouping is the real intent, express it as `:groups` in `app.edn`
and let each target render the group in its own way). Rack already draws its own
panel from `:rack-components` and is unaffected.

## 4. Add the five sections to every target overlay

For each app × target, add `:capabilities` (and reshape the existing Rack keys into
`:host` / `:presentation` / `:mapping`). The existing `:module`, `:patch-bay`,
`:rack-components`, `:geometry`, `:generate-views` map as follows:

| v1 key | v2 home |
|---|---|
| `:module` | `:host` |
| `:patch-bay` | `:mapping :patch-bay` |
| `:rack-components` | `:presentation` |
| `:geometry` | `:geometry` (unchanged) |
| `:generate-views` | `:capabilities` (e.g. `{:rack-panel false}`) |
| `:application :slug/:panel-svg/:title` | `:host` / `:presentation` |

**Per-app matrix** (apps that exist today):

| App | has `app.edn` | outputs w/ MIDI | box/text in app | needs rack? |
|---|---|---|---|---|
| gbloink | ✓ | — | — | ✓ |
| timeslider | ✓ | **yes** | — | ✓ |
| kdiagram | ✓ | **yes** | **yes** | ✓ |
| tileland | ✓ | — | — | ✓ |
| zewp | ✓ | — | — | ✓ |
| galileo | ✓ (untracked) | — | — | ✓ |
| quantum | ✓ (untracked) | — | — | — (no `rack.edn`) |
| sandsonify | ✓ (untracked) | — | — | — (no `rack.edn`) |
| goldenpond | **✗** (still in `layouts/`) | — | — | ✓ (in `layouts/rack`) |

`gbloink` has a borderline case worth flagging while we are here: several knobs set
`:output :midi-note` (e.g. `"redspeed"`). That is a MIDI-flavoured semantic tag on
an app-level control; in v2 consider `:feeds :note` (host-neutral) with the target
interpreting it.

## 5. Goldenpond — migrate from `layouts/` in the same pass

`goldenpond` is the one app not yet moved into `apps/`. Its sources are
`layouts/openfl/goldenpond.edn` (+ `.layla`) and `layouts/rack/goldenpond.edn`.
Migrate it into `apps/goldenpond/app.edn` + `openfl.edn`/`openfl.layla` +
`rack.edn`/`rack.layla` *using the v2 shape directly*, so it never exists in v1.
`generate.sh` already falls back to `layouts/` for non-migrated apps; once
goldenpond has an `app.edn`, remove it from that fallback.

## 6. Rollout order and verification

1. Land generator v2 (§1) and re-commit the JAR + `.sha256`.
2. Migrate `goldenpond` into `apps/` in v2 shape (§5) — it has no v1 history to
   migrate, so it is the test subject.
3. Apply §2–§4 to the six committed apps one at a time, running after each:
   - `./generate.sh <app> all` then `./generate.sh <app> all --check`
   - the headless tests for that app (`hxml/tests/…`)
   - the native metadata test (`bridge/native/tests/WorldOfCakeControlMetadata_test.cpp`)
4. Apply the same to `galileo`, `quantum`, `sandsonify` (currently untracked).
5. Finally, remove the `layouts/` fallback and any remaining `layouts/openfl`,
   `layouts/rack` sources.

## 7. Deliberately not done here

The actual EDN and generator edits are **not applied** in this pass, because the
generator is v1 and the EDN and generator must change together (a v1 JAR rejects
v2 EDN). The generator source is here in `laylagen/`, so §1 is an in-repo change;
it only needs the external Layla language source to rebuild the JAR. Applying the
EDN half alone would break every `generate.sh` run. The two documents
(`TARGET_OVERLAY_SCHEMA.md` and this one) are the review artefact; once reviewed,
apply §1 to `laylagen/`, rebuild the JAR, then apply §2–§4 in order.
