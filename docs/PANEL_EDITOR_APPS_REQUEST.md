# Request: panel editor support for the `apps/` source layout

> **Historical document.** It predates the November 2026 reorganisation, so its paths are the old ones (`Source/`, `bridge/`, `derivatives/`, `layouts/`, `hxml/tests/`). `CODEBASE_LAYOUT.md` §5 maps them to the current layout.

From the session restructuring WoC's layout sources, to the session working on `panel-editor/`.

## What changed

Layout sources are moving from one Layla/EDN pair per app (`layouts/openfl/<app>.layla` + `.edn`) to an **app definition plus per-target overlays**:

```text
apps/<app>/app.edn        what the app is, for every target: controls, kinds, ranges, labels,
                          tooltips, defaults, choices, outputs, model parameters
apps/<app>/openfl.edn     OpenFL overlay: geometry and presentation (view hooks, colours, icons,
                          presentation styles, boxes, padding, spacers)
apps/<app>/openfl.layla   OpenFL layout (plain Layla, unchanged language)
apps/<app>/juce.edn       {:extends :openfl}: the VST is the OpenFL panel
apps/<app>/rack.edn/.layla  Rack (out of scope for the editor, as before)
```

The build config for a target is `app.edn` with the target's overlay deep-merged on top. Read these first:

- `docs/APP_TARGETS.md`: the design, the rationale, and the merge rules (§4).
- `docs/BUILD_INSTRUCTIONS.md`: the build shape (generate, then compile) and `generate.ps1`.

**Status:** TimeSlider has been migrated (`apps/timeslider/`) and its old `layouts/*/timeslider.*` files have been deleted; the editor handles both shapes. The other five apps are still under `layouts/` and will move over in later phases.

## Changes needed in the editor

1. **Per-app source detection.** An app is *migrated* if `apps/<app>/app.edn` exists. Otherwise it is *legacy*, and the editor keeps working exactly as today on `layouts/openfl/<app>.*`. Both kinds will coexist until migration finishes.

2. **Render from the resolved config.** For a migrated app, the panel is `openfl.layla` rendered with the resolved config for target `openfl`: `app.edn` with `openfl.edn` (and its `:extends` chain, empty for OpenFL today) deep-merged on top. Merge rules (`APP_TARGETS.md` §4):
   - Maps merge recursively, key by key.
   - Any other overlay value replaces the base value; vectors are replaced, not concatenated.
   - An overlay key whose value is `nil` removes the key.
   - `:extends` names a parent overlay, resolved first.

   The generator implements this as `worldofcake.laylagen.targets/resolve-target` (`app-dir`, `target`), returning `{:config … :layla … :chain …}`, and `targets/deep-merge`. Please use those rather than reimplementing them, so the editor and the build cannot disagree. They are in `laylagen/src/worldofcake/laylagen/targets.clj` now, and will be in the vendored JAR once it is rebuilt (see "JAR" below).

3. **Edit the right files.** For a migrated app the editor edits three sources, not two:
   - the layout: `openfl.layla`
   - the OpenFL overlay: `openfl.edn` (geometry and presentation; most visual edits belong here)
   - the app definition: `app.edn` (semantics shared with the VST and Rack)

   A simple, honest UI is enough: one text pane per file, a rendered preview of the merged result, and saves that write each file as edited. Whether visual edits are routed automatically into the overlay is your call. If they are, they belong in `openfl.edn` unless they change semantics (labels, ranges, defaults, choices), which belong in `app.edn`.

4. **Validate the merged result before writing anything,** as the editor does today with `model/panel`, then write all changed files together (keeping the existing restore-on-failure behaviour). Extend the revision/conflict check to cover all three files.

5. **Never write `layouts/` for a migrated app.** No change to the legacy path otherwise.

6. **Tests.** Cover a migrated app (TimeSlider) and a legacy one (Gbloink): load, render, save round trip, and a conflict.

7. **EDN features the renderer must understand** (all used by the current panels; some may already be supported):
   - `%label` container names in Layla
   - `:box` components on labelled containers, with `:fill`/`:fill-alpha`/`:border`/`:border-alpha`/`:padding` (padding insets the container's children)
   - `:text` headings
   - `:show-label false` on knobs
   - `:icon` on buttons and toggles (icon op lists are in `laylagen/src/worldofcake/laylagen/icons.clj`)
   - `:choice-range {:from :to :format}` on semantic selects, expanding to one choice per integer
   - `:presentation "compact"` and `"segmented"`
   - `:outputs`, which has no visual effect and can be ignored

## JAR

`vendor/layla/worldofcake-laylagen.jar` needs rebuilding to include `targets.clj`. My rebuild failed because the file is locked, presumably by the running editor server. When convenient, stop the server and run from the WoC root (Git Bash):

```bash
LAYLA_ROOT=/g/PRODUCTION/MAIN_PROJECTS/language_oriented/langdev/layla MAVEN_ROOT="$USERPROFILE/.m2/repository" bash laylagen/package-worldofcake-laylagen.sh
printf '%s  vendor/layla/worldofcake-laylagen.jar\n' "$(sha256sum vendor/layla/worldofcake-laylagen.jar | cut -d' ' -f1)" > vendor/layla/worldofcake-laylagen.jar.sha256
```

Then `.\generate.ps1 -Check` should pass for every app.

## Coordination

- Please don't change the generator (`laylagen/`), `apps/`, `layouts/` (except through the editor) or the build scripts; those belong to the restructuring work. Tell Phil if the editor needs something from them.
- When the editor handles migrated apps, tell Phil. I will then delete `layouts/openfl/timeslider.*` and `layouts/rack/timeslider.*`.
- Coming next on my side, and relevant to you:
  - **Phase 2:** generated code moves to per-target trees under `generated/<target>/`. This doesn't affect the editor's sources, but check anything that reads `Source/generated/` or `bridge/native/worldofcake/generated/`.
  - **Phase 3:** repetition in EDN (`:repeat`, `{n}` placeholders, palettes), so `app.edn`/overlays will contain templates. The editor will need to render the *expanded* config. I will add the expansion to `resolve-target` so the editor gets it for free.
  - **Phase 4:** the remaining apps move to `apps/`.
