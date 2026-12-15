class_name LevelUpPolicy
extends RefCounted
## When a pending level-up choice may be spent. Levels are always gained at
## once; this only decides whether the choice panel may open.

## The one switch for the "only between fights" difficulty rule. There is no
## options menu or settings file yet; when there is, this becomes the default of
## a persisted setting and `Main.level_up_requires_clear` reads that instead.
const REQUIRE_CLEAR_DEFAULT := false


## True when the panel may open: something is pending and, with the rule on, no
## enemy is alive (one still in spawn grace counts as alive).
static func can_open(pending_choices: int, require_clear: bool, enemies_alive: int) -> bool:
	if pending_choices <= 0:
		return false
	return not require_clear or enemies_alive <= 0
