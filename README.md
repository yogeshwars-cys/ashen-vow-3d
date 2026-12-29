# Ashen Vow (3D)

A first-person, story-driven sword game built from the Ashen Vow plot hook. You are a dead soldier who said yes to a
kind voice. It has sent you to Castle Indrel to end a cult. An opening ride, four chapters, two bosses, two endings.

## Play

**First time after downloading:** open the folder once in the Godot 4.7.2 editor, or run
`godot --headless --path . --import`, and let it finish (a few minutes). The game does not start before that.

Double-click `AshenVow3D.exe`. It opens this folder with Godot 4.7.2 from `D:\Tools\Godot` (set `GODOT_BIN` to use
another copy), so it needs Godot on the machine. To make a stand-alone build, install Godot's export templates and
export from the editor.

| | |
|---|---|
| Move, jump | WASD, Space |
| Dodge, run | Shift: tap, hold |
| Map | M |
| Slash | Left mouse; the way the mouse is moving chooses the line of the cut |
| Blade mode | Hold right mouse: time slows, the mouse turns the cutting line, left mouse (or a flick) cuts |
| Parry | Q, just before the blow lands |
| Flask, use, change blade | R, E, mouse wheel or Tab (1, 2, 3) |
| Pause, fullscreen | Esc, F11 |

Things worth knowing:
- Parry an acolyte and its heart shows. Cut through the heart in blade mode to take back health and fervour.
- Armour only opens along its glowing seam. Chains, stakes and the boss's arms also care about the angle.
- Two more blades are standing in the nave for anyone who looks.

## How it is put together

- `scripts/levels/` one script per chapter; `scripts/world/` the building kit, lighting and level toolkit
- `scripts/slicer/` real mesh cutting with closed caps, for bodies and props alike
- `scripts/player/`, `scripts/enemies/`, `scripts/boss/`, `scripts/ui/`, `scripts/core/`
- `docs/PROGRESSION.md` the plan for the full game, part by part, and what is done
- `docs/CONTRACT.md` how the parts talk to each other; `docs/STORY.md` the story; `scripts/core/story_data.gd` every line

## Remaking things

    bash tools/figures.sh soldier       sculpts a figure again (soldier, driver, horse, knight)
    python tools/build_indrel.py        Castle Indrel as seen from afar
    python tools/build_atarax.py        the land, from the drawn map (places and roads: tools/atarax_plan.py)
    python tools/dress_atarax.py        its woods, villages, ruins and light
    python tools/sky_zones.py           which sky stands over which land, from the drawn sky map
    bash tools/dead.sh <names>          the undead, the snakes and the serpent's head
    python tools/build_kit.py           the houses, towers and walls it uses
    bash tools/far_kit.sh               the pictures that stand in for them far away; run after build_kit and an import
    python tools/build_map_sheet.py     the map on M, from the land
    bash tools/trees.sh                 the trees, and the pictures that stand in for them far away
    bash tools/materials.sh <names>     bakes ground, stone and wood in Blender (needs Blender 5.2)
    python tools/drape.py               the driver's cloak (then tools/figures.sh driver)
    python tools/build_cliff.py         the cliff beside the road and the valley behind it
    python tools/cut_voice.py <1> <2>   cuts the ride's two recordings; the cut times are at the top of the script
    python tools/make_audio.py <names>  makes only the named sounds again
    bash tools/look.sh, tools/rooms.sh  pictures of the land and the ride, and of the later levels
    python tools/fix_imports.py         run after adding a texture, then import again

After remaking a model or a sound, open the project in Godot once (or run it with `--headless --import`).

## Check

    bash tools/check.sh                 every script compiles
    godot --path . --disable-vsync --fixed-fps 30 res://tests/t_seams.tscn -- --metres=250     nothing pops into view on the road
    godot --headless --path . res://tests/t_roads.tscn      every road can be walked
    bash tools/serpent.sh [--shots]     the pillars and the whole fight with the Gutteral Serpent
    bash tools/play.sh                  a bot plays the ride, all four chapters and both endings with the real controls
    godot --headless --path . res://tests/t_player.tscn     also t_enemies, t_boss, t_ui, t_life, t_core
    godot --headless --fixed-fps 30 --path . res://tests/t_ride.tscn     the opening, line by line
    godot --path . res://tests/t_slicer.tscn                needs a window
    godot --path . --disable-vsync --fixed-fps 4 res://tests/t_cost.tscn     what each part of the reveal costs; run it alone

`godot --path . -- --chapter=nave --checkpoint=crossing --god --perf` jumps straight to a place.
