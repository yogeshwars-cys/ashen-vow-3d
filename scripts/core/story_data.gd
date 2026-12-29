## Lines, notes and chapter cards. A line is [speaker, text, seconds].
class_name StoryData
extends Object

const SPEAKERS: Array[StringName] = [&"voice", &"vesna", &"choir", &"acolyte", &"soldier", &"knight", &"none"]

const CHAPTERS: Dictionary = {
	&"arrival": {"title": "Atarax", "objective": "", "quiet": true},  # quiet: no title card, the level opens itself
	&"outskirts": {"title": "Atarax", "objective": "", "quiet": true},
	&"nave": {"title": "The Ossuary Nave", "objective": "Drop the bell. Go down after it."},
	&"choir": {"title": "The Hanging Choir", "objective": "Silence the forty."},
	&"altar": {"title": "The Altar", "objective": "Keep the vow, or cut it."},
}

const NOTES: Dictionary = {
	&"tally": {"title": "Tally", "text": "Twelve before me, by the marks. All the same hand. No. All the same vow."},
	&"masks": {"title": "Masks", "text": "The slit is narrow so that it cannot see us looking."},
	&"soldier": {"title": "The hymn", "text": "Our side sang the same hymn as theirs. I noticed it too late to mention it."},
	&"abbess": {"title": "If he comes", "text": "If he comes, do not hate him. He thinks it is morning."},
	&"norelis": {"title": "Norelis", "text": "We voted to stay. Eleven to nine. The nine stayed as well, which was kind of them."},
	&"port_dirac": {"title": "Harbour book", "text": "No ship in ninety days. The lamp is kept lit. Nobody has told the lamp."},
	&"nomenia": {"title": "The bell rope", "text": "Rung at dusk for those still on the road. If you can hear this, we meant you."},
	&"illenwood": {"title": "Cut into a door", "text": "They do not come from the castle. They come back to it."},
	&"wire": {"title": "Thorn wire", "text": "The thorns are not for penance. It cannot enter where it already hurts."},
}

const LINES: Dictionary = {
	&"ride_sure": [
		[&"soldier", "Are you sure, if this is what you must do?", 3.9],
	],
	&"ride_none": [
		[&"soldier", "None that has stepped foot into Atarax after the Nadis has returned..", 4.7],
	],
	&"ride_piece": [
		[&"soldier", "Not in one piece, at least.", 3.0],
	],
	&"ride_name": [
		[&"soldier", "I- Can I at the very least know your name, sire?", 4.5],
	],
	&"ride_pause": [
		[&"knight", "...", 3.0],
	],
	&"ride_nameless": [
		[&"knight", "I have no name.", 3.0],
	],
	&"ride_here": [
		[&"soldier", "We're here.", 2.2],
	],
	&"ride_luck": [
		[&"soldier", "I wish you good luck on your expedition.", 3.0],
	],
	&"ride_debt": [
		[&"soldier", "Helnia will always be in your debt.", 3.4],
	],
	&"out_start": [
		[&"voice", "He turned that horse quickly, didn't he? They always do.", 3.8],
		[&"voice", "Follow the road down, my knight. You promised.", 3.4],
	],
	&"out_walk": [
		[&"voice", "That is Castle Indrel. They have kept something of mine at the bottom of it for a very long time.", 5.0],
	],
	&"out_ward": [
		[&"voice", "The Nadis drove three stakes into this land to keep me out. The red light stands over each. They are annoyingly good at it.", 6.0],
		[&"voice", "Slow the world down, lay your blade along the line of light, and cut.", 4.2],
	],
	&"out_ward_more": [
		[&"voice", "Another. Along the line, my knight.", 2.8],
	],
	&"pillars_seen": [
		[&"voice", "Look what they have done to the stake. Something out in the swamp is feeding it, and those pillars carry it here.", 5.4],
		[&"voice", "You have the Light in your hands, my knight. Lay them on the pillars. But not on one that is still being fed.", 5.4],
	],
	&"pillar_fed": [
		[&"voice", "No. It fills again as fast as you empty it. Follow the flow back to where it begins.", 4.4],
	],
	&"pillar_guarded": [
		[&"voice", "Not while its brood still lives. Clear them away first.", 3.4],
	],
	&"pillar_1": [
		[&"voice", "There. That one runs clean. Now the one it was feeding.", 3.6],
	],
	&"pillar_2": [
		[&"voice", "Two. Can you hear the water? It doesn't like this at all.", 3.8],
	],
	&"pillar_3": [
		[&"voice", "One left, down by the swamp. Mind where you put your feet.", 3.8],
	],
	&"pillar_4": [
		[&"voice", "Good. That is all of th-", 2.0],
		[&"voice", "Step back from the water. Now.", 2.6],
	],
	&"serpent_up": [
		[&"voice", "It ate the whole town. It never even chewed.", 3.4],
	],
	&"serpent_tail": [
		[&"voice", "Tail and teeth. Meet either as it lands and it will reel. Cut whatever it leaves within reach.", 4.0],
	],
	&"serpent_spent": [
		[&"voice", "It has spent its breath. Now. Cut while it lies there.", 3.2],
	],
	&"serpent_brood": [
		[&"voice", "It is calling its young.", 2.4],
	],
	&"serpent_venom": [
		[&"voice", "It is bringing something up. Slow the world and cut every drop of it out of the air.", 4.4],
	],
	&"serpent_choke": [
		[&"voice", "It's choking. Its belly, my knight, go in close and open it!", 3.6],
	],
	&"serpent_choke_again": [
		[&"voice", "Again. All the way this time.", 2.4],
	],
	&"serpent_end": [
		[&"voice", "There they are. All of Basetone.", 3.6],
		[&"voice", "Take what is useful and leave the rest. The stake will give way now.", 4.0],
	],
	&"out_wards_two": [
		[&"voice", "One. You could feel that, couldn't you? I could.", 3.4],
	],
	&"out_wards_one": [
		[&"voice", "Two. They'll have heard it up at the mills by now.", 3.4],
	],
	&"out_wards_done": [
		[&"voice", "And that's the last. The bridge behind Ironskeep will let you by.", 4.0],
	],
	&"out_acolyte": [
		[&"voice", "One of them stayed behind. Be careful. He looks like someone who has made up his mind.", 4.6],
	],
	&"out_forty_one": [
		[&"acolyte", "Forty-one.", 1.8],
		[&"acolyte", "Oh, no. Forty-one.", 2.6],
	],
	&"out_catacombs": [
		[&"voice", "They buried everyone facing the castle. In case someone called them.", 4.2],
	],
	&"out_crypt": [
		[&"acolyte", "We only had to keep it standing one more winter.", 3.4],
	],
	&"out_fristown": [
		[&"voice", "Fristown. They milled bread for the whole coast here. Now look what they hang from the sails.", 5.0],
	],
	&"out_square": [
		[&"acolyte", "Tell her the bridge... tell her it's open.", 3.4],
	],
	&"out_ironskeep": [
		[&"voice", "Ironskeep held against three kings. Then someone inside simply opened the door.", 4.6],
	],
	&"out_yard": [
		[&"voice", "Quiet again. Go through, before they count each other.", 3.6],
	],
	&"out_shut": [
		[&"voice", "Not yet. Their stakes still hold it. Look for the red light.", 3.6],
	],
	&"out_gate": [
		[&"voice", "Your trial begins now. I'll be with you the whole way down.", 4.0],
	],
	&"sky_orange": [
		[&"voice", "The rain has stopped. Look up. Even the sky is telling you to turn back.", 4.4],
	],
	&"sky_red": [
		[&"voice", "It never gets dark here, and it never gets light. This is what is under everything they built.", 5.0],
	],
	&"out_edge": [
		[&"voice", "Not that way. There is nothing left out there to go back to.", 3.8],
	],
	&"nave_enter": [
		[&"vesna", "That will be the front door. The last one didn't wipe his feet either.", 4.2],
		[&"voice", "An old woman in the walls. You needn't answer her.", 3.2],
		[&"vesna", "He can't. None of them could. The ninth used to nod.", 3.8],
	],
	&"nave_parry": [
		[&"voice", "Don't step back from this one. Meet his blade just as it lands and he'll come open like a door.", 5.0],
	],
	&"nave_three": [
		[&"vesna", "You cut well. They all did.", 2.8],
		[&"vesna", "The next three are brothers. I did ask them to go home.", 3.6],
	],
	&"nave_cantor": [
		[&"vesna", "Mind the singer. She isn't singing at you. She's singing so it won't hear the rest of us.", 5.0],
	],
	&"nave_aisle": [
		[&"vesna", "The fourteenth drowned in there. In a foot of water. I still don't know how he managed it.", 5.0],
	],
	&"nave_penitent": [
		[&"vesna", "That's Brother Osk. He had us weld it shut with him inside.", 3.8],
		[&"voice", "Ordinary strokes will only spark on him. Find the seam of light, slow down, and cut along it.", 5.0],
	],
	&"nave_osk": [
		[&"vesna", "He grew beans, before. Terrible beans. We ate every one.", 4.2],
	],
	&"nave_bell": [
		[&"vesna", "You'll be wanting the stair, and the bell is hanging over it. That's what the bell is for.", 4.8],
		[&"voice", "Three chains, my knight. Each is marked where it would like to be cut.", 4.2],
	],
	&"nave_fall": [
		[&"vesna", "Ninety years we kept that up.", 3.0],
		[&"voice", "Down you go.", 2.0],
	],
	&"choir_enter": [
		[&"choir", "He's here, he's", 1.3],
		[&"choir", "late. He's very late.", 2.2],
		[&"choir", "We kept your place for you.", 2.8],
		[&"vesna", "Don't answer them. It only starts an argument.", 3.2],
	],
	&"choir_fight": [
		[&"voice", "It will reach down for you. When an arm sticks in the floor, cut straight across it.", 4.6],
		[&"voice", "Three of those and the whole thing comes down to where you can talk to it.", 4.2],
	],
	&"choir_head_1": [
		[&"choir", "That was Tam. He was afraid of", 1.9],
		[&"choir", "heights. All this time, poor Tam.", 2.8],
	],
	&"choir_head_2": [
		[&"choir", "You had a brother. He owed you", 2.0],
		[&"choir", "fourpence. He still does.", 2.6],
	],
	&"choir_head_3": [
		[&"choir", "Your mother called you in from the field because it was", 2.6],
		[&"choir", "getting dark. It was only getting dark.", 2.8],
	],
	&"choir_head_4": [
		[&"choir", "You weren't brave. You were standing at the", 2.4],
		[&"choir", "back. We were all at the back.", 2.6],
	],
	&"choir_head_5": [
		[&"choir", "You said yes because it was the first", 2.2],
		[&"choir", "kind voice all day.", 2.8],
	],
	&"choir_head_6": [
		[&"choir", "It's very quiet with only me.", 3.2],
	],
	&"choir_break": [
		[&"choir", "I will burn until nothing is left to burn. That's how it ends, the vow.", 4.6],
		[&"choir", "We never read that far. Nobody does.", 3.2],
		[&"voice", "It is going to rush you. Turn it aside three times.", 3.4],
	],
	&"choir_open": [
		[&"voice", "There. Once, through the heart.", 2.8],
	],
	&"choir_end": [
		[&"choir", "Thank you.", 3.4],
		[&"vesna", "That's the lights going. They only burned for company.", 4.0],
		[&"voice", "One door left, my knight.", 2.8],
	],
	&"altar_hooks": [
		[&"vesna", "I scratched the numbers in myself. It didn't seem right to leave them blank.", 4.8],
	],
	&"altar_last_hook": [
		[&"vesna", "I hadn't got round to that one.", 3.2],
	],
	&"altar_door": [
		[&"vesna", "That's close enough. I'm not armed. I'm only in the way.", 4.0],
	],
	&"altar_truth": [
		[&"vesna", "You were told we pray to it. We pray at it. It dozes off if you're dull enough.", 5.0],
		[&"vesna", "The war, the voice in the mud, the light behind this door. That is one animal.", 5.2],
		[&"vesna", "It lives on promises, and a dying man will promise anything.", 4.4],
		[&"vesna", "Forty of you have walked down here to rescue it. You met them upstairs.", 4.8],
		[&"vesna", "And the people you killed on the way in were the lock.", 4.2],
		[&"voice", "I have never told you a lie, my knight.", 3.2],
		[&"vesna", "No. It just stops talking at the useful moment.", 3.8],
		[&"voice", "I am so hungry.", 3.0],
	],
	&"altar_choice": [
		[&"vesna", "I can't hold it shut any more. So. You can walk in, like the others.", 4.6],
		[&"vesna", "Or you can cut it. Three times, right through. It'll have your hands for that, and I'm sorry. They're good hands.", 6.6],
		[&"voice", "Come in. You only have to walk.", 3.2],
	],
	&"altar_cut_1": [
		[&"voice", "Oh. None of you has ever done that before.", 3.4],
	],
	&"altar_cut_2": [
		[&"voice", "Stop. I was kind to you. I was the only one who was kind.", 4.0],
	],
	&"ending_forty_first": [
		[&"none", "THE FORTY-FIRST", 4.0],
		[&"voice", "There you are. Take your time.", 3.4],
		[&"voice", "Get up, my knight. You promised.", 4.0],
	],
	&"ending_ashen": [
		[&"none", "ASHEN VOW", 4.0],
		[&"vesna", "Look at that.", 2.6],
		[&"vesna", "Weather.", 4.0],
	],
}
