# Cutscene Sequencer

Godot **4.x** editor plugin for cutscene / sequence authoring beyond `AnimationPlayer`: a **clip timeline** with markers/goto, binding slots, sync waits, and triggers.

Standalone — no dependency on annotation-addon / IoC.

## Install

1. Copy `addons/cutscene_sequencer/` into your project (or clone this repo and open it).
2. Project → Project Settings → Plugins → enable **Cutscene Sequencer**.
3. Open the **Sequencer** bottom panel.

MIT licensed (`LICENSE`).

## Author a sequence

1. In the Sequencer panel: **New** (or **Load** a `.tres`).
2. **Import anim…** — browse a PackedScene → pick an AnimationPlayer → pick an animation → import as a clip.
3. **+Track** / **+Marker** / **+Slot** as needed (default track kind is **animation**).
4. Scrub the ruler; drag clips (move / stretch handles); Solo/Mute live on the track header after the scene-root name.
5. Select a clip or marker to edit fields in the side inspector (animation name, binding slot, waits).
6. **Save** to a path like `res://demo/sample_sequence.tres`.

Binding slots map names → `NodePath` defaults (e.g. `anim` → your scene’s AnimationPlayer). Missing required slots are highlighted in the toolbar when an edited scene is open.

Property-track authoring and free-floating Signals tracks are **out of v1** (legacy data only). Default tracks come from PackedScene animation import — header shows the scene root icon + name.

## Play at runtime

Add a `SequencePlayer` node, assign a `SequenceResource`, optionally set `binding_overrides`, then:

```gdscript
$SequencePlayer.play()
# play(from_time), pause(), resume(), stop(), seek(time, fire_events)
```

Authority helpers for v1: `lock_camera` / `lock_input` booleans (advisory flags for your game code).

Open `demo/demo.tscn` in this repo for a PackedScene animation track (`demo/anim_source.tscn` root **Actor**) + timeout wait + sequence-level triggers. Press **Enter** to replay.

## Resources

| Type | Role |
|------|------|
| `SequenceResource` | duration, tracks, markers, bindings, timeline triggers |
| `SequenceTrack` | kind: animation / scene / audio / camera / signal / property |
| `SequenceClip` | start, length, rate, ease, payload, optional wait/triggers |
| `SequenceMarker` | time, id, optional `goto_target_id` |
| `SequenceBinding` | slot name → default `NodePath` |
| `SequenceWait` | signal / method / node-in-range / timeout; fail → goto or abort |
| `SequenceTrigger` | emit / call / bus at time or clip enter/exit |

## V1 limits

- Not a full NLE (no multi-cam grading, waveforms, collab).
- Markers + goto only — no FSM graph UI.
- No property-track authoring (does not reimplement the Animation timeline).
- Camera track is basic (`make_current`).
- No networked authority.
- Editor preview drives an in-panel `SequencePlayer` against the edited scene root via binding overrides.

## Layout

```
addons/cutscene_sequencer/
  plugin.cfg
  plugin.gd
  resources/          # Sequence* Resource scripts
  runtime/sequence_player.gd
  editor/sequencer_panel.gd
  editor/animation_import_dialog.gd
demo/                 # sample scene + anim_source + factory
```
