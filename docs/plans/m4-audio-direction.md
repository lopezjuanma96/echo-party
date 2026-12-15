> Status: proposal by the visual designer (GPT-6.3 Astra), 2026-12-15. Not implemented and not yet approved by the user.

# Echo Party audio proposal · The cracked bell

Give the court a single recognizable instrument. A clear brass attack belongs to the active keeper. Echoes answer with softer glass partials a fifth above. Enemies bend the same note out of tune, cut off its tail, or rattle the clapper. The gate is the first time the broken bell rings cleanly in full. Leave the court quiet between encounters so the player can hear the next warning.

## Cue score

| Event | Sound and timing |
| --- | --- |
| Brute, Hexcaller, Slinger | A low iron scrape starts with the slam circle. A beating pair of pitches sustains for the locked cast. A tight string tone tracks the dart and a dry click marks aim lock. Cut warnings on cancellation or defeat. Play the low crack, falling toll or dart hiss at actual resolution or release. |
| Interrupt and contact | A successful interrupt cuts the drone with a sharp, high two-note answer. Drifter and Skitter get a short clack and a rasp on contact. Give neither a predictive cue. |
| Hero and echoes | A brush of air for arcs, a thin brass ping for thrust, glass for Wand and Staff, and a cord snap for Sling. Play on release. Add a separate impact only on a confirmed hit. Give roll a cloth flick, Mend a rising third, player hurt a dry low knock, and defeat a descending shower of fragments. Echo loss drops one voice out of the chord. |
| Commands, loot and progression | One acknowledgement per accepted focus, hold or regroup. A tiny double strike on pickup, a quieter accent on charm activation, a distinct use or refusal, and one upward interval when a level becomes available. Keep menu focus, confirm, back and roster placement short and quiet. |
| Rooms and Trials | A latch and clear fifth at gate opening. Reuse the upper note as a 0.28 s breath on arrival. Start the Trial warning with three spaced knocks. Let the clear chord resolve once, suppressing a simultaneous gate chime. |

## Reproducible production and integration

Write an offline Godot generator in `tools/audio/generate.gd`. Store the score as frequencies, partial gains, decay times, envelopes and integer seeds. Sum damped sine partials at 1, 2.01, 2.72, 4.07 and 5.43 times the fundamental. Mix in a few milliseconds of locally seeded, filtered noise for strikes and longer noise envelopes for cloth. Bake 48 kHz mono 16-bit PCM WAVs with short edge fades and peak headroom into `assets/audio/`. Record the Godot version and SHA-256 manifest. Regenerate twice and compare bytes. Use no samples, downloads or simulation RNG.

A small `src/audio/court_audio.gd` node would own a capped pool of players. Bind existing room, encounter, party, loot and progression notifications in `src/main/main.gd`. Use `src/actor/hero_actor.gd`, `src/player/player.gd`, `src/combat/hit_effect.gd` and `src/enemy/{enemy,brute,hexcaller,slinger}.gd` for successful actions and warning edges. Bind menu events in `src/ui/court_menu.gd` and `src/main/resolution_screen.gd`. Keep cues independent of sprite availability. Stop room voices on departure, pause combat with the tree and let menus sound while paused.

Reserve warning voices, group simultaneous pack impacts within 50 ms and mix echoes about 6 dB below the hero. Check two-echo crossfire in mono, interruptions, pause and rapid room changes. Muting audio must leave all visual information and the full run matrix intact.
