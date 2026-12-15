class_name ExperienceRules
extends RefCounted
## How kill XP reaches each member of the party. The curve itself lives in
## `HeroProgression`; these rules decide how much of a reward a recipient gets.

## Kill XP is full up to FADE_START and falls in a straight line to nothing at
## FADE_END, per recipient, so out-levelled enemies stop leveling a party.
const FADE_START := 8
const FADE_END := 20
## Share of a reward an echo earns, after its own fade. The hero earns all of it.
const ECHO_XP_RATE := 0.5


## 1.0 up to FADE_START, 0.0 from FADE_END.
static func fade(level: int) -> float:
	if level <= FADE_START:
		return 1.0
	if level >= FADE_END:
		return 0.0
	return 1.0 - float(level - FADE_START) / float(FADE_END - FADE_START)


## XP a recipient at `level` gets from a reward of `base`. Never below 1 while
## the fade is above zero, so a small reward still counts.
static func reward_for(base: int, level: int, is_echo: bool) -> int:
	if base <= 0:
		return 0
	var scaled := float(base) * fade(level) * (ECHO_XP_RATE if is_echo else 1.0)
	if scaled <= 0.0:
		return 0
	return maxi(1, roundi(scaled))
