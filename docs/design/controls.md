# Casting And Controller

Part of [Game Design](../game-design.md). Numbers are provisional.

## Casting

- **Click casting** (the default). Pressing a spell key arms the spell: the range, the area and the
  target show, and a line under the hero names the cast and cancel buttons. The attack button (left
  click, or RT) casts it at the aim; nothing is spent until then.
  - Cancel: the second attack button (right click, LT), `Esc` or Start (`pause`), or the same spell
    key again. Another spell key switches the armed spell.
  - `self` and `around_self` spells cast on the press. If another spell is armed it stays armed.
  - The confirming and the cancelling input never also attack, and stay quiet until released.
    Attack buttons already held when a spell is armed stay quiet until released too, so a held
    left button cannot cast: a cast needs a fresh press.
  - An invalid click spends nothing, says why (`No one needs healing`, `No enemy in range`, ...)
    and keeps the spell armed.
  - Moving, dodging, echo commands and the item key work while armed. Attacks wait.
  - Death, a room change, any menu opening (the tree pausing: pause menu, sheets, resolution) and
    losing the spell disarm it.
- **Quick casting** is the earlier rule: hold the key to aim, release to cast, right click or `Esc`
  while held cancels (consumed, no attack). Options setting `Casting: Click / Quick`, saved in
  `settings.cfg` under `[input] casting = "click" | "quick"`, default Click.
- **Press buffer**, 0.15 s (`Player.input_buffer`, `ClickCasting.BUFFER`):
  - A dodge pressed while on cooldown with at most 0.15 s left fires when ready, in the direction
    the hero moves at that moment. With more time left it does nothing, as before.
  - In Click mode, a spell key pressed with at most 0.15 s of cooldown left arms the spell (or casts
    an around-self one) when the cooldown ends. With more time left it says `Mend — 0.3s`.
  - Both clear on death, on a menu opening, on a cancel (right click, LT, `Esc`, Start, room
    change) and, for the spell, on any other spell press.

## Controller

| Control | Action |
| --- | --- |
| Left stick | move |
| Right stick | aim; an armed spell's reticle |
| RT / LT | `basic_attack` / `secondary_attack` (press, hold and release all available) |
| A | `dodge` (and `interact`) |
| X, Y, B, RB | `spell_1` to `spell_4` |
| LB | `use_item` |
| D-pad up / down | `echo_strategy` / `echo_hold` |
| D-pad left / right | `address_previous` / `address_next` |
| L3 | `echo_regroup` |
| R3 | `echo_focus`: the enemy nearest the aim |
| Back | `level_up` (character sheets; was RB) |
| Start | `pause` |

- **Aim** is whichever device was used last (`InputPrompt.device`). A mouse must travel 24 px within
  12 physics frames to take over (a small jitter does not); a key, a click or any pad button or a
  stick pushed past 0.5 switches at once. With the pad, aim is the right stick while it is pushed
  past 0.3, else its last direction for 1.5 s, else the hero's facing (the last move direction).
  `get_spell_aim()` is the point 200 px along it, so it never needs a mouse.
- **Aim assist**, pad attacks only: the aim turns to the nearest enemy (not spawning) within 15
  degrees of it and 360 px. The mouse never has it.
- **Reticle.** An armed spell on the pad has a reticle the right stick moves at up to 460 px/s,
  relative to the hero, inside the cast range and the room. Friend and enemy spells snap instead: the
  stick picks the best target within 55 degrees of its direction (angle first, then distance); with no
  friend there it picks yourself, with no enemy it keeps the current one. It starts on the most
  wounded friend (Mend), the nearest enemy toward the stick, a harmful ground spell on the enemy
  toward the stick, Sanctuary on the most wounded friend. Switching device mid-aim keeps the spell
  armed and starts the reticle where the mouse was.
- **Rumble.** 0.12 s weak on any hit that lands, 0.28 s strong on one of 20% of maximum health or
  more. Only while the pad is the device in use. Options setting `Rumble: Off / On`, saved as
  `[input] rumble`.

## Menus

Every menu works with a pad: D-pad or left stick moves focus, A accepts, B goes back, Start closes the
pause menu. Godot lacks A and B on `ui_accept` and `ui_cancel`, so `InputBindings.install` adds them.
Menu columns wrap (no dead end). On the roster screen use the D-pad and A, arrows and
`Space`, a click or the row number. A move that loses a hero needs the destination again, Start
or `Enter` to confirm. X offers to discard the waiting hero. B cancels like `Esc`. With no preview, Start or
`Enter` leaves the Echo Stones or starts a run outside the hub. The 0.4 s input guard already covers the held triggers, A and the
spell buttons. The sheets: LB / RB turn pages (LB was forward only), A chooses, X undoes, B or Back
closes.

## Prompts

`InputPrompt.for_action(&"interact")` returns `[E]` on a keyboard or mouse and `(A)` on a pad, read from
the live input map. Also `label(action)` (no brackets), `label_on(action, device)`, `by_device(keys, pad)`
for text that is not an action, and `revision`, which changes with the device: a screen that draws
prompts compares it each frame (`ActionBar`, `CharacterSheets`, `ResolutionScreen` do). Used in the
hotbar, the HUD lines, the level-up indicator, the sheets, the roster, the pause menu and the
controls guide. The guide lists both devices for every row, built from the input map.
