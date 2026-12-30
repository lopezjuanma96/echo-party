# The Hub

Part of [Game Design](../game-design.md). Numbers are provisional.

The hub is a room where the hero really walks. It is the home between runs and
the only place where party decisions are made. It uses the same engine and
camera as the rooms, in the same `Main` scene.

## Entering and leaving

- The title button says **Play** whether or not a save exists. If a hero is
  waiting to be placed, a line under it says so ("Hero 7 is waiting to be
  placed").
- Play opens the hub with the party's echoes standing about, memorial heroes
  as statues, and a fallen hero as a pale figure waiting to be placed.
- After every death or victory the game returns to the hub within a couple of
  seconds. The hero arrives at the spot beside the Gate, a few steps from it.
- The only way out into a run is the Gate. The pause menu's "Return to title"
  from the hub loses nothing and says so.
- Nothing runs in the hub: no enemies, no timer, no XP, no drops, no Trial.
  Echo commands do nothing. Character sheets (level-up) are not available.
  Attacks and spells work.

## Stations

Walk close and a prompt appears. Press `interact` (E, controller A).
Distances are in pixels from the station's centre.

| Station | Reach | What it does |
| --- | --- | --- |
| Gate | 120 | Names the zone, this run's Trial and its needs, and whether the party covers each one. Shut, with the reason, while a fallen hero has no place. |
| Echo Stones | 118 | Opens the Echo Stones roster screen over the hub. A loss or a discard previews the party before you confirm. When nobody waits, rows start at 2. Close it with Esc / controller B or "Back to the hub". |
| Armoury | 100 | Change armour and weapon sets for the hero and each echo. |
| Training dummy | 96 | Takes hits, shows damage numbers and a rolling damage per second. Never dies, gives nothing. |
| Lending pedestal | 84 | Lends a job at level 5, 7, 9 or 11 until you walk out. |
| Run board | 84 | Reopens the last run's summary. |
| Statues, echoes, fallen figure | 70–80 | Show who they were or are while you stand near. Using one opens the Echo Stones too, since they stand around them. |

The Gate says what the Trial tests and that nothing is required to enter.
A need is covered when some roster echo, by its chosen weapon set, provides
it. The hero is not counted. The Armoury shows how a weapon set would change
this coverage.

## Armoury

- Each person has a tab. Switch with Q/E or LB/RB, or click the tab.
- Pick Head, Body or Feet on the figure, or a weapon set to its left. The next
  hero can prepare one set for each job. An echo has its recorded job's set.
- One slot's list stays open so the comparison stays in view. Click a slot or
  press Enter / A to move into its list. Left from the list returns to that slot.
  The worn piece comes first, then the other owned pieces. Small, dim silhouettes
  at the end explain where to find equipment.
- Hover over a piece or move focus to it to compare it with what is worn.
  The numbers use the next hero's starting build or the echo's recorded level,
  choices and skills. Multipliers are percentages. ▲ means better and ▼ means
  worse, so a shorter cooldown gets ▲. Weapon sets show both actions, the first
  weapon's numbers and any change to the party's Trial coverage.
- Click a piece or press Enter / A to wear it. “Take off” empties an armour slot.
  Changes apply and save at once. Esc / B or Back returns to the hub.

## Training dummy

- Damage per second is the damage of the last 5 seconds divided by the time
  since the first of those hits, with a floor of 1 second.
- Press `interact` beside it to reset the counter.
- It is fixed to the ground: a push rocks it and never moves it.
- It leaves no trace: no XP, drops, kills or save changes.

## Lending pedestal

- Choose a job and a level (5, 7, 9, 11). The hero fights as that job with the
  spells and weapons it has by then, its attribute picks alternating between the
  class's primary attribute and Vitality.
- It ends at the Gate, at "Give it back", or on leaving for the title. It never
  touches the real build or the save.

## Run summary

On arriving after a death or victory a panel shows: cause, room reached, time,
level, what each echo did (level, healing, casts, whether it stood to the
end), and what was unlocked. When someone waits for a place it ends with the
next step ("Hero 4 needs a place. Go to the Echo Stones."). Move or press any
key to put it away; it ignores input for the first 0.8 s. The board by the Gate
reopens it. It is kept for the session only, not saved. It sits in the free band
at the foot of the screen, right of the dummy's name, so it never covers the
Echo Stones, the figures, a station's name or the HUD.

## One message at a time

The hub says one thing at once, decided in `HubRules.message`: the prompt of the
station the hero stands at, then the run summary, then a notice about the save, then
the next step, then a tip.
Walking up to a station puts an open summary away (the board keeps it). The
summary, the station card, the hub's own line and the tips all sit in the same
band at the foot of the screen.

The next step is a short line while it matters: with a fallen hero waiting it
reads "Hero 4 needs a place. Go to the Echo Stones." and the same arrows that
point to the Gate when it is open point at the Echo Stones, until the hero has a
place. Then the arrows go back to the Gate.

The one notice today is for a save migrated past the change of levels: "Levelling
changed: your echoes were released. Gear and zones are kept." It takes the next
step's line, comes back after a station's card, and is gone for good once the hero
leaves the hub.

## First visit

With an empty save only what works yet is shown: the Gate and the Armoury. The
Echo Stones, run board and statues appear once there is something to put on
them. One line points at the Gate and says nothing else. The idea of echoes
comes later, as the first-time tip "premise", when the first hero has fallen and
waits in the hub: it shows once per computer, after the summary, and ends with
the same next step, so the hub line gives way while it shows.
