# Agent rules — Cutscene Sequencer

For **every** UI / editor feature in this repo:

1. **Design / chrome first.** Follow Godot editor patterns (Animation property tree, Scene tree, FileSystem, Inspector pickers). Prefer Tree + EditorIcons, `EditorInterface.get_editor_theme()`, multi-step flows — not OptionButton chains or ad-hoc chrome.
2. **Think the UX through before coding.** Happy path, empty/missing bindings, back/cancel, what is v1 vs deferred.
3. **Self-review before finish.** Remove deprecated chrome (e.g. non–PackedScene “Signals” / mislabeled tracks). Demo UI must match the v1 model — no contradictory leftover tracks or labels.
4. **Full-frame screenshots** after any UI change into Project Library  
   `/cursor/stores/bc-ae975f08-9b94-494c-9e25-5b8f470dc2b1/media/sequencer-demo/polish/`  
   (entire dialogs/panels in frame; no clipped chrome).

Canonical Project copy:  
`/cursor/stores/bc-ae975f08-9b94-494c-9e25-5b8f470dc2b1/docs/agents-ui-chrome.md`
