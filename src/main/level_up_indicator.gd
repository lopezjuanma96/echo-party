class_name LevelUpIndicator
extends PanelContainer
## HUD cue that level-up choices are waiting. It only displays what `Main` hands
## it: how many choices wait, the key that opens them, and why they cannot open
## yet. A later art pass skins it (see `docs/art-direction.md`).

const PULSE_HZ := 1.0
const PULSE_LOW_ALPHA := 0.55

@onready var _label: Label = $Margin/Text

var _pulses := true


func _ready() -> void:
	visible = false


func _process(_delta: float) -> void:
	if not visible:
		return
	if not _pulses:
		modulate.a = 1.0
		return
	var phase := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * PULSE_HZ)
	modulate.a = lerpf(PULSE_LOW_ALPHA, 1.0, phase)


## `waiting_reason` is empty when the panel can open now.
func present(count: int, key_hint: String, waiting_reason: String) -> void:
	visible = count > 0
	if count <= 0:
		return
	_pulses = waiting_reason.is_empty()
	_label.text = text_for(count, key_hint, waiting_reason)


static func text_for(count: int, key_hint: String, waiting_reason: String) -> String:
	var title := "LEVEL UP" if count == 1 else "LEVEL UP ×%d" % count
	return "%s · %s" % [title, key_hint if waiting_reason.is_empty() else waiting_reason]
