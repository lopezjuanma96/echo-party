class_name LevelUpPolicy
extends RefCounted
## Two separate questions. The character sheets are for looking, so they open
## whenever play is live. Spending a pending level-up is a second rule on top.

## The one switch for the "only between fights" difficulty rule. There is no
## options menu or settings file yet; when there is, this becomes the default of
## a persisted setting and `Main.level_up_requires_clear` reads that instead.
const REQUIRE_CLEAR_DEFAULT := false


## True when the sheets may open: nothing else owns the screen. Pending choices
## and enemies do not matter.
static func can_open_sheets(
	defeat_pending: bool, resolution_visible: bool, pause_menu_visible: bool, sheets_visible: bool
) -> bool:
	return not (defeat_pending or resolution_visible or pause_menu_visible or sheets_visible)


## True when a pending choice may be spent: something is pending and, with the
## rule on, no enemy is alive (one still in spawn grace counts as alive).
static func can_choose(pending_choices: int, require_clear: bool, enemies_alive: int) -> bool:
	if pending_choices <= 0:
		return false
	return not require_clear or enemies_alive <= 0
