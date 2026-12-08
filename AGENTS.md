# Agent rules — Cutscene Sequencer

## What this product is

A Godot **cutscene sequencer**: a timeline of **animation clips** imported from **PackedScenes** (scene → AnimationPlayer → animation), plus markers, waits, triggers, and binding slots.

It is **not** a second AnimationPlayer property-key timeline. Do not reimplement property tracks, invent parallel track kinds for the demo, or treat free-floating “Signals” / mislabeled rows as first-class v1 chrome. V1 tracks are PackedScene-rooted (header = root icon + root name, then Solo/Mute).

## Behavior rules (think smart — avoid correction loops)

1. **Design / chrome / UX first**, then code. Match Godot editor patterns (Animation property tree, Scene tree, FileSystem, Inspector pickers): Tree + EditorIcons, `EditorInterface.get_editor_theme()`, multi-step flows.
2. **Smallest change that fits the v1 model.** Don’t invent parallel systems or track types “for completeness.”
3. **When unsure, match Animation editor chrome** — never guess with OptionButton chains or ad-hoc dialogs.
4. **Self-review before “done.”** Kill leftover deprecated UI (non–PackedScene tracks, contradictory demo labels) in the same change.
5. **Full-frame screenshots** after any UI change into Project Library  
   `/cursor/stores/bc-ae975f08-9b94-494c-9e25-5b8f470dc2b1/media/sequencer-demo/polish/`  
   (entire dialogs/panels in frame; no clipped chrome). Doc-only changes need no new shots.

## Before implementing

- Sketch happy path, empty/missing bindings, back/cancel; name what is v1 vs deferred.
- Prefer Godot stock controls; dialogs must fit the viewport.

## Before finish (checklist)

- [ ] Visible chrome matches the PackedScene-clip v1 model
- [ ] No leftover deprecated tracks/labels in demo or default UX
- [ ] Would sit next to AnimationPlayer’s UI without looking alien
- [ ] Full-frame polish screenshots if UI changed

Canonical Project copy (shared chrome rules):  
`/cursor/stores/bc-ae975f08-9b94-494c-9e25-5b8f470dc2b1/docs/agents-ui-chrome.md`
