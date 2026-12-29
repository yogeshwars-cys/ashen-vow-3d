# Progression

The plan for the full game, set by the owner on 2026-12-26 after the first playable version. Where this file and
STORY.md disagree, this file wins. Parts are built **one at a time, in order**; a part is done when the owner has played
it and said so.

## Rules for every part (owner)
- **Not abrupt.** Nothing starts in the middle. Threat and horror creep in slowly, and places lead into each other.
- **Sound and textures need a large revamp**, not a polish.
- Indrel looms in the distance from the start and gets closer.

## The road

| # | Part | What happens (owner) | Status |
|---|---|---|---|
| | **ACT I: ATARAX OUTSKIRTS** | Much milder threats. The horror creeps in the further in we go. | |
| 1 | Arrival in Atarax | The new opening. The knight arrives in Atarax. Indrel is seen far off. | built, waiting for the owner to play it: the ride, then he steps down and the wagon leaves |
| 2 | Villages and towns | Gloomy, overrun by cultists. The knight passes through them as checkpoints on the way to Indrel. | first version built in the open land, waiting for the owner to play it |
| | **ACT II: GETTING IN** | | |
| 3 | The way into Indrel | Hard. The cult is concentrated here and he has to fight through it. | a small version only: Ironskeep, the bridge and the gate have camps |
| | **ACT III: CASTLE INDREL** | The castle itself becomes somewhat alive the deeper he goes. | |
| 4 | The Hanging Choir | One of the first bosses. | first version exists |
| 5 | The living corridor | A boss corridor: hands reach out from inside it, with eyes. | to do |
| 6 | The Mage Cultist | Boss. | to do |
| 7 | The Blood Wyvern Rider | Boss. | to do |
| 8 | The Leader of the Cult | Final boss of Indrel Castle. | to do |

## The map (owner's drawing, `docs/map/atarax_drawing.png`)

Built as real land from the drawing: 8 m to a pixel, about 5 km across. `docs/map/atarax_relief.jpg` shows the result.

| | Places, in order |
|---|---|
| **Checkpoints of the story** (gold on the map) | way in from Helnia, Basetone, Altar Catacombs, Fristown, Ironskeep, Castle Indrel |
| **Optional** (green) | Norelis, Port Dirac, Nomenia, Illenwood |

The order of the story places is read from the drawing's road, not stated by the owner. All of them can be walked to and
into. Beyond the edge of the drawing a wall of haze turns the knight back.

## Basetone and the first boss (owner, 2026-12-26)

- The land must not be naked, bland or empty: filler trees, houses, ruins, water, enemies crawling around. The ambience
  "should scream death and rot".
- Basetone is ravaged and pillaged, full of dead and undead. Things burn with **black fire that never goes out**. Corpses
  lie, hang, are impaled, are burned.
- Beside it a **swamp** with disgusting snakes, and half-snake humans.
- **Puzzle:** pillars around Basetone give off corrupted energy. The knight purifies them with his holy power while clearing
  out the snakes and snake-men.
- Solving it raises **The Gutteral Serpent**, the first boss: very large, scary, disgusting. It comes up from the depth of
  the swamp and fuses with the enemies, limbs and little snakes.
  - Phase 1, to **40 percent** of its health (owner, later the same day; first it was 60): dodge or parry tail **and bite**, which
    keep coming and do not stop in phase 2 either.
  - Phase 2: it also spits venom. **The game never forces blade mode**: the player enters it and cuts the venom down. Only when
    he has cut all of it does the belly open; then he goes close and cuts it.
    The limbs of the people it swallowed pour out.
  - Loot: serpent scales, fang, venom sac.

## The sky (owner's drawing, `docs/map/sky_drawing.png`)

| Sky | Where | What the owner wrote |
|---|---|---|
| Grey | the way in, the cliffs, Basetone, the Altar Catacombs; the north-west coast | gloomy clouds and dark greyish rain that hides the red sky beyond |
| Orange | a ring round the grey (Fristown, Norelis), and the whole north and east | creeps in as the rain stops; "looks like the sky tells you to turn back" |
| Blood red | Port Dirac, Ironskeep, Castle Indrel | underneath the heart of the horrors |

`tools/sky_zones.py` reads the zones straight from the drawing into `assets/textures/sky_zones.png`; the colours are
`SKIES` in `scripts/world/atmosphere.gd`. Each stretch of sky has the colour of the land under it, so from Norelis one sees
red over Indrel. Under the rain nothing of the others shows.

## What exists and where it goes

| Now | In the new plan |
|---|---|
| `level_arrival` (wagon ride) | Part 1, first scene. Leads into the open land. |
| `level_outskirts` (the open land) | Parts 1 to 3. The Killing Field was removed on 2026-12-26 at the owner's wish. |
| `level_nave` (Ossuary Nave, bell) | Not mentioned by the owner. See question 2. |
| `level_choir` (stair, boss) | Part 4. The fight works; it needs a proper lead-in, new sound and textures. |
| `level_altar` (Vesna, two endings) | After or instead of part 8. See question 3. |
| Blade mode, slicing, parry, three blades, acolyte, penitent, cantor, menus, saves | Carry over. |

## Sound and texture today
- The ride's dialogue is the owner's recording, cut by `tools/cut_voice.py` (which also writes the mouth movement).
- Every other sound and piece of music is generated by `tools/make_audio.py`; none is recorded. Steps cover ash, stone,
  water, grass and wood. Ambiences: heath, sea, woods, nave; one combat track.
- Twelve materials modelled in full detail in Blender and photographed from above (`tools/bake_materials.py`): heath, leaf
  litter, track, cliff rock, masonry, flagstones, hewn stone, ash, planks, bark, two kinds of branch.
- Still the older 1024 px pictures: bone, red cloth, flesh, gold, rust, wax. Nothing yet for thatch, plaster or living castle flesh.

## Proposed, not yet agreed
- Revamp sound and textures with each part, starting with what every part shares (steps, swings, hits, voices, base
  materials) in part 1, so nothing is redone twice.
- The ladder of dread: part 1 has almost no fighting, part 2 one or two cultists at a time, part 3 crowds.

## Open questions for the owner
0. **The serpent's loot:** what are the scales, the fang and the venom sac for?
1. ~~The Killing Field~~: answered, removed.
2. **The Ossuary Nave:** keep it as the first hall inside Indrel, before the Choir, or cut it?
3. **The Leader:** Mother Vesna, or someone new? She is unarmed in the current ending, where the cult turns out to be
   guarding the world from the Light. Does that truth and the two-ending choice stay, after the final boss?

## Log
- 2026-12-26: plan recorded. No part started.
- 2026-12-26: part 1, opening scene built (`level_arrival`): fade in on a silent wagon ride, a young Helnian soldier in
  plate asks three things, the knight nods and at last says "I have no name." Subtitles follow the recording, which
  differs a little from the first written lines and adds "Not in one piece, at least."
  Added without being asked, to confirm: helmets on stakes going by in the silence, driver and horse, Indrel visible
  to anyone who looks ahead, hold E to skip.
- 2026-12-26: the ride extended to the owner's wishes. Orange grey sky; a cliff beside the road hides Atarax and closes in;
  the sky turns red grey as rain sets in; the cliff ends and Castle Indrel stands across the valley; the wagon stops and
  the soldier says his three farewell lines (second recording).
  **Indrel's look is settled:** modelled on Cologne Cathedral from the owner's photo (`tools/build_indrel.py`): twin open
  spires, transept front, crossing spire, thicket of pinnacles, black stone, ember-lit windows, on a rock with a broken
  outer wall and a town below. Later parts should match it.
- 2026-12-26: the map built as terrain and put into the ride, so the end of the cliff opens on all of Atarax. Graphics
  revamp: one shared haze that thickens with distance and is warmer toward the light, new sky, film-like tone curve, baked
  materials in every level, trees, villages and ruins, hair in single strands for the soldier, a simulated cloak for
  the driver. The Killing Field now shows the real Castle Indrel under the same sky.
  Measured on the owner's laptop at 1080p: the reveal takes 16.5 ms a frame on the graphics card, the other levels run at
  76 to 121 frames a second.
- Clashes to settle when the next scene is written: the Killing Field has the knight waking under corpses, and
  Vesna later says none of the Light-touched could give a name.
- 2026-12-26: Killing Field removed; the whole map is one level that can be walked, `level_outskirts` on `scripts/world/atarax.gd`.
  **How detail follows the player:** every building has three forms, all standing in the same place: furnished inside
  (within about 40 m), the outer walls, and beyond about 330 to 420 m a picture of the real building taken from twelve
  sides and lit by the real light. Trees turn into pictures at 110 to 140 m. Grass, stones and ferns grow only around the
  player. Cultists are raised within 210 m. Each change is dissolved over a stretch of ground, never switched. The
  distances shrink or grow by themselves with the graphics card's load.
  Added without being asked, to confirm: the three wards and the veil on the bridge, the gifts at the four optional
  places, hold Shift to run, M for the map.
  Not measured: speed. The numbers taken that day were spoiled by a second copy of the game running.
- 2026-12-26: the land filled with death, Basetone ravaged, the swamp, the four pillars and **The Gutteral Serpent** built.
  About 28,000 dead and ruined things are strewn over the land (`tools/dress_atarax.py`), 535 black fires, ponds, dead woods.
  The dead walk, crawl, feed or lie waiting (`scripts/world/haunt.gd`): wretches everywhere, snakes in the swamp, snake-men
  round the pillars.
  **The puzzle:** a pillar cannot be cleansed while another still feeds it or while its brood lives; the flow in the air shows
  the order, and the last one stands in the swamp.
  **The fight**, rebuilt after the owner found it endless: it could only be wounded for a moment after each tail blow. Now the coil
  along the shore, the tail and the lowered head bleed at any time; a parry makes it reel.
  Owner on the second and third versions: too rhythmic, too abrupt, no warning, and never a gap: "aggression is the flurry, not
  constant tireless attacks". So: it leans out over the knight (and may bite, by chance), then a **flurry** of three to five blows
  about 1 to 2 seconds apart, then it is **spent** for 3 to 5 seconds, lies breathing in reach, takes a quarter more, and nothing comes.
  A parry makes it reel and costs it one blow of the flurry. A glint comes a third of a second before every blow; the sweep warns longest.
  Every heavy blow throws up the water (`scripts/world/splash.gd`), shakes the view, rumbles the pad and sounds `water_crash`.
  Each opened belly costs it 22 percent, so one or two openings end it. `tests/t_serpent` plays it with real controls, once skilled and
  once without a single parry, and fails if the fight cannot be won.
  Added without being asked, to confirm: black fire holds Basetone's stake until the serpent is dead, a ring of black fire
  closes the swamp during the fight, and it calls three snakes at 80 percent.
  Swamp first hung over lower ground as a square sheet (owner's complaint, same day): now a dug basin with banks, and
  `tools/dress_atarax.py` reports any water that runs over its rim and anything that hangs in the air.
  The loot is kept and listed on the map, but does nothing yet.
- 2026-12-26: the owner's sky map built (see above): rain and lightning in the grey, falling ash and a low heartbeat of a sound
  in the red, wet or dry ground to match. The Voice says a line the first time the knight walks into the orange and the red.
