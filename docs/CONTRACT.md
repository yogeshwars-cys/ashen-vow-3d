# Ashen Vow 3D: technical contract

Every component is built separately against this file. Signatures here are fixed. If one is impossible, keep going
with the closest thing and say so in your report; don't silently change it.

Engine: Godot 4.7.2 (GDScript, typed), Forward+, Jolt physics, 60 Hz physics with interpolation.
Godot: `D:/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe` (call it GODOT below).
Target: 60 fps at 1080p on an RTX 3050 Laptop 6 GB. FSR2 render scale 0.75 by default.

## Rules for every job
- Edit only the files your job owns. Never touch `../` (the 2D game), git, or another job's files.
- Typed GDScript, tabs, `class_name` on shared classes, short doc comment on top of each file. No comment or text
  anywhere that credits an AI tool. Temp files only in `logs/tmp`.
- Units metres, +Y up, forward is -Z for every actor, camera and character model. Feet at y=0.
- Use unscaled time for anything the player's hands feel (look, blade aim): `TimeFx.real_delta(delta)`.
- Missing assets must never crash: go through `Assets` and `Sfx`, which fall back silently.
- After adding a `class_name`, run `GODOT --headless --path . --import` once. If "Identifier not found" is about
  another job's class that does not exist yet, guard it or load it lazily; don't write that job's file.
- Prove it works: a test scene `tests/t_<job>.tscn` + `.gd` that asserts behaviour, prints `PASS <name>` /
  `FAIL <name>` lines and quits with code 0/1 in under 30 s: `GODOT --headless --path . res://tests/t_<job>.tscn`.
  Visual jobs also render windowed and save PNGs to `logs/shots/<job>_*.png`, then LOOK at them and fix what's bad.
- Finish with a report under 25 lines: files, how you verified (real output), what is weak or unverified.

## Input actions (made in code by `Controls`)
move_forward W, move_back S, move_left A, move_right D, jump Space, dodge Shift, attack LMB, blade_mode RMB (hold),
parry Q or mouse side button, interact E, flask R, weapon_next mouse wheel down / Tab, weapon_prev wheel up,
weapon_1..3, pause Esc, skip Enter. Gamepad bindings too (attack X, dodge B, blade_mode LT, parry LB, look right stick).

## Physics layers (bit numbers) — constants in `Layers`
1 WORLD, 2 PLAYER, 3 ENEMY (bodies), 4 ENEMY_HURT (areas), 5 PLAYER_HURT, 6 SLICEABLE (static/props), 7 DEBRIS, 8 INTERACT.

## Shared classes — job `core`
`HitInfo` (RefCounted): damage:float, poise:float, direction:Vector3, point:Vector3, kind:StringName
(&"light" &"heavy" &"riposte" &"blade" &"bolt" &"slam"), stroke:Vector2, source:Node, parryable:=true.
`BladeCut` (RefCounted): plane:Plane (world), origin:Vector3 (camera), forward:Vector3, stroke:Vector2, damage:float,
source:Node.
Protocols (duck-typed):
- damageable: `func take_hit(hit: HitInfo) -> StringName` -> &"hit" &"blocked" &"parried" &"dead" &"immune"
- cuttable: `func on_blade_cut(cut: BladeCut) -> StringName` -> &"cut" &"core" &"blocked" &"ignored"
- interactable: `func interact(player: Node) -> void`, `func interact_text() -> String`
A collider that belongs to a bigger thing carries `set_meta(&"owner_node", node)`; `Layers.owner_of(collider) -> Node`.
`stroke` is the direction the blade travels on screen: x right, y UP, normalised.

Autoload `Game` (scripts/core/game.gd)
- signals: said(speaker:StringName, text:String, seconds:float), objective_changed(text), chapter_started(id, title),
  note_found(id), boss_started(title), boss_health(ratio), boss_ended(), enemy_killed(enemy, how:StringName),
  player_died(), checkpoint_reached(id), ending_started(id), hit_landed(result:StringName, kind:StringName),
  prompt(text) ("" clears)
- vars: player:Node3D, level:Node3D, chapter:StringName, checkpoint:StringName, flags:Dictionary, notes:Array[StringName],
  settings:Dictionary (sensitivity, fov, master, music, sfx, shake, quality, invert_y, hold_blade, subtitles)
- say(line_id) plays a list from `StoryData.LINES`; queued, never overlapping. say_text(speaker, text, seconds).
- set_flag(name, value=true), has_flag(name). new_game(), continue_game(), has_save(), save_game(),
  goto_chapter(id, checkpoint=&""), respawn(), start_ending(id). Save file `user://vow3d.save` (JSON).
- `Main` (scenes/main.tscn, scripts/core/main.gd) owns fades and swaps levels: `res://scripts/levels/level_<id>.gd`
  (extends `LevelBase`). A chapter that has no level file yet loads a grey test room.
Autoload `TimeFx`: hitstop(seconds, scale=0.02), slow(key:StringName, scale), release(key), shake(amount, seconds),
  shake_offset() -> Vector3 (rotation, radians), real_delta(delta) -> float. Engine.time_scale = lowest active request.
Autoload `Assets`: model(name) -> Node3D (instance of assets/models/<name>.glb, or a labelled grey primitive),
  has_model(name), mat(name) -> Material (assets/textures/<name>_albedo/_normal/_orm.png, triplanar world, cached; plain
  colour when missing), tex(name) -> Texture2D or null. mat names: stone_wall, stone_floor, bone_wall, wood_old, iron_rust,
  cloth_red, flesh, ash_ground, gold_leaf, wax.
Autoload `Sfx`: play(name, at=null, volume_db=0.0, pitch=1.0), loop(name, volume_db) -> AudioStreamPlayer,
  music(name, fade=2.0). Files `assets/audio/<name>.wav|ogg`; `<name>_1.._n` are random variants. Buses Music, Sfx, Voice.
`StoryData`: LINES {id: [[speaker, text, seconds], ...]}, NOTES {id: {title, text}}, CHAPTERS {id: {title, objective}}
  written from docs/STORY.md. Speakers: &"voice" &"vesna" &"choir" &"acolyte" &"none".
Autoload `Dev`: command line after `--`: `--chapter=<id>`, `--checkpoint=<id>`, `--autopilot=<file>`, `--shot=<png>@<sec>`
  (repeatable), `--quit-after=<sec>`, `--god`, `--skip-intro`, `--perf` (prints avg/1% low fps, draw calls, VRAM every 5 s).
  Autopilot line format `<frame|+n> <verb> [args]`: press, release, tap <action>; look <dx_px> <dy_px>; stroke <dx> <dy> <frames>
  (mouse motion spread over frames); teleport x y z; face <node_path|x y z>; shot <png>; waitfor <flag>; print <expression>; quit.

## Slicing — job `slicer`
`MeshSlicer` static: `slice(mesh:Mesh, plane:Plane, cap:Material) -> Dictionary` {above:ArrayMesh, below:ArrayMesh,
cap_center:Vector3, cap_radius:float} or {} when the plane misses. Plane in mesh space. Keeps normals, tangents, UVs, colours
and every surface's material; the cap is its own surface with correct winding and planar UVs, and handles concave and
several separate loops, and open (non-watertight) meshes without crashing.
Autoload `Slicer`: `slice_node(node:Node3D, cut:BladeCut, opts:={}) -> Array[RigidBody3D]`. Handles MeshInstance3D children,
bakes skinned meshes with bake_mesh_from_current_skeleton_pose() first. Pieces are RigidBody3D on DEBRIS+SLICEABLE with convex
hulls, pushed apart along the plane normal, cuttable again (`SlicePiece.on_blade_cut`) until smaller than 0.12 m. Max 48 pieces;
the oldest fade out. opts: cap (Material), impulse, hide_source (default true), sfx, burst (&"blood" &"dust" &"sparks" &"light").
`Sliceable` (Node3D script): put on a prop to make it cuttable in one line; signal cut_done(pieces); optional
`required_angle_deg` (-1 none) and `angle_tolerance` for angle puzzles, showing a glowing guide line when it matters.
Budget: 8k-triangle mesh cut in < 12 ms on this machine; report the measured number.

## Player — job `player`
`Player` (CharacterBody3D, scripts/player/player.gd, scene scenes/player.tscn), group `player`. take_hit as above.
vars health/max_health 100, stamina/max_stamina 100, fervour/max_fervour 100, flasks 3, weapon:StringName, blade_mode:bool,
blade_stroke:Vector2, locked:bool, camera:Camera3D, god:bool. Signals died(), parried(attacker), cut_made(result).
Movement: walk 4.6 m/s, snappy accel, jump 1.1 m, coyote and buffer 0.1 s, step-up 0.35 m, dodge = 4 m dash in 0.22 s with
0.2 s i-frames in the held direction (back if none).
**Normal slashes (LMB)**: the slash follows the way the mouse is moving at the click (last 0.12 s); if it is still, the weapon's
combo pattern alternates. Startup/active/recovery from `WeaponData`, input buffered. The hit is a swept fan of rays along the
blade's real arc, each target once per swing. Hitstop 0.05 light, 0.11 heavy; camera kicks along the stroke.
**Blade mode (hold RMB)**: needs fervour > 8, drains 12/s real time. time_scale 0.12, FOV 78 -> 60 eased in 0.12 s real, sword
raised beside the view, screen shader on. The mouse draws the cut: motion rotates a luminous line through the crosshair that
follows the drag direction, and the view turns at 30%. **A fast flick cuts along the flick; LMB cuts along the line now shown.**
0.13 s real between cuts, each costs 5 fervour. A cut makes a BladeCut through the camera, reaches 3.2 m, and calls
on_blade_cut on everything the plane slab touches. What you see is what gets cut: the first cut lands exactly on the line.
**Parry (Q)**: 0.2 s window; success returns &"parried", staggers the attacker, gives 25 fervour, 0.12 s hitstop.
**Absolution**: when a cut passes through an enemy's exposed ember heart the result is &"core": full stamina and fervour, +40
health, 0.35 s near-freeze with a gold flash. Killing with normal hits gives 12 fervour.
Death: Game.player_died, then Game.respawn() at the last checkpoint.
Weapons `WeaponData` (scripts/player/weapon_data.gd): longsword (Penitent longsword, balanced, 3-hit), greatsword (Ossuary
greatsword, slow, heavy, breaks guard), rapier (Thorn rapier, fast thrusts, long reach). Models sword_penitent, sword_ossuary,
sword_thorn, hands gauntlet_arm: hilt at origin, blade along +Y.
`ViewModel` (scripts/player/view_model.gd): arms and sword animated in code with springs: idle sway, look lag, bob, landing
dip, three-stage swings (anticipation, fast arc, follow-through) for any stroke angle, blade-mode stance, parry, flask, and
a ribbon trail along the real blade path. Drawn so it never clips into walls.

## Enemies — job `enemies`
`EnemyBase` (CharacterBody3D, group `enemy`): vars health, poise, state:StringName (idle patrol alert chase circle windup strike
recover stagger broken dead), target. take_hit, on_blade_cut, signal died(how). Spawn: `EnemyBase.spawn(kind, parent, pos, yaw)`.
At most 2 attack at once (token system), the rest circle. Wind-ups are 0.45 s or longer, readable in pose, with a glint and sound.
- acolyte: 45 hp, two swipes and a lunge with a hooked knife. Any blade cut kills.
- penitent: 160 hp, heavy, blocks normal hits (sparks, &"blocked") until poise breaks; guard line on the armour shows an angle:
  a blade cut within 25 degrees of it splits the plate, a second cut kills. Overhead slam, sweep, charge.
- cantor: 60 hp, keeps 8 m away, sings red blood bolts that can be parried back or cut in half; screams when you get close.
- wretch: 34 hp (24 crawling), one slow swipe. Moods: roam, crawl, feast, lie (looks like a corpse until someone comes near).
- snake: 14 hp, low and quick, one lunge. - naga: half man, half snake; claws, a lunge, and venom that a blade can split.
Broken enemies expose an **ember heart**: a small glowing box in the chest, visible through the body in blade mode.
Death by cut goes through Slicer with a dark flesh cap and red-gold ember burst; death by hits collapses and burns to ash.
Rig: models are skinned GLBs with this skeleton (job `rig`): hips, spine, chest, neck, head, upper_arm_l/r, forearm_l/r,
hand_l/r, thigh_l/r, shin_l/r, foot_l/r. All animation is made in code by `BodyAnimator` (scripts/enemies/body_animator.gd):
poses blended with springs, foot planting by two-bone IK, hit reactions pushed from the hit direction.

## Boss — job `boss`
`HangingChoir` (scripts/boss/hanging_choir.gd): `start()`, signals health_changed(ratio), defeated(). See STORY.md chapter 3.
`GutteralSerpent` (scripts/boss/gutteral_serpent.gd): states sleep, rise, coil, rage, venom, choke, dying, dead; signals woke, spitting, choking, defeated.
`Taint` (scripts/world/taint.gd): a pillar; feed(other), touch(), signals cleansed, refused(why).

## World — job `kit`, then `levels`
`Kit` static builders returning Node3D with collision and Assets materials: floor_slab, wall, column_cluster, pointed_arch,
rib_vault_bay, stairs, lancet_window, balustrade, buttress, candle_stand, candle_field, torch, pew, bone_wall, bell_with_chains,
stake_with_body, wagon_wreck, iron_gate, banner, rubble, prie_dieu (checkpoint). Merge static geometry per material and level
section; repeated props through MultiMesh. `LevelBase`: build(), spawn_point(checkpoint) -> Transform3D, helpers trigger(area,
callable, once), checkpoint(id, pos), spawn_wave(list, on_clear), note(id, pos), door(...). `Atmosphere.make(preset)` presets
land, nave, choir, altar, morning: Environment, sky, volumetric fog, key light.

## Interface — job `ui`
scripts/ui: title screen, HUD, subtitles, note reader, pause and settings, death screen, chapter card, endings, credits. Reads
Game signals and Game.player only. HUD is minimal and hides out of combat. Serif lettering, bone on black, gold for the light.
