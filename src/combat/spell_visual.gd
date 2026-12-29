class_name SpellVisual
extends Node2D
## Presentation only. Positions passed by the spell system are in world space.

const HealPulse := preload("res://src/combat/heal_pulse_effect.gd")
const CourtEffects := preload("res://src/combat/court_effects.gd")
const GRID := Vector2(2, 2)
const MINT := Color("5bd98a")
const GOLD := Color("ffe376")
const BLUE := Color("71b9ff")
const VIOLET := Color("c9a1ff")
const IMPACT_SECONDS := 0.26

var _path := PackedVector2Array()
var _id: StringName
var _radius: float
var _duration: float
var _elapsed := 0.0
var _progress := -1.0
var _follow: Node2D
var _following := false


static func spawn(
	parent: Node, spell_id: StringName, at: Vector2, radius: float, duration: float,
	follow: Node2D = null
) -> SpellVisual:
	var fx := SpellVisual.new()
	fx._id = spell_id
	fx._radius = radius
	fx._duration = duration
	fx._follow = follow
	fx._following = follow != null
	fx.top_level = true
	fx.z_as_relative = false
	parent.add_child(fx)
	fx.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
	fx.global_position = follow.global_position if follow != null else at
	if spell_id == &"mend":
		var pulse := HealPulse.new()
		fx.add_child(pulse)
		pulse.configure(radius, MINT)
	elif spell_id == &"shield_bash":
		fx.z_index = 2
	return fx


## Snapshot the resolved chain. No target selection or tracking during the flash.
static func chain(parent: Node, points: PackedVector2Array, duration := 0.22) -> SpellVisual:
	if points.size() < 2:
		return null
	var fx := spawn(parent, &"chain_spark", points[0], 0, duration)
	for point in points:
		fx._path.append(point - points[0])
	return fx


func set_progress(p: float) -> void:
	_progress = clampf(p, 0.0, 1.0)
	queue_redraw()


func _process(delta: float) -> void:
	if _following:
		if not is_instance_valid(_follow) or not _follow.is_inside_tree():
			queue_free()
			return
		global_position = _follow.global_position
	_elapsed += delta
	if _elapsed >= _duration:
		if _id == &"meteor":
			spawn(get_parent(), &"meteor_impact", global_position, _radius, IMPACT_SECONDS)
		queue_free()
	elif _id != &"mend":
		queue_redraw()


func _draw() -> void:
	if _duration <= 0.0:
		return
	var p := _elapsed / _duration
	match _id:
		&"chain_spark":
			modulate.a = minf(1.0, (1.0 - p) * 3)
			for i in range(1, _path.size()):
				CourtEffects.spark(self, _path[i - 1], _path[i], int(p * 5))
			if _path.is_empty():
				CourtIcon.draw_spell(self, _id, Vector2.ZERO, 2)
		&"challenge", &"bell_breaker", &"ember_wall", &"blessing", &"still_air", &"bell_toll", &"censer_smoke":
			modulate.a = minf(1.0, (1.0 - p) * 8)
			if _radius > 4:
				_rim(PixelFX.SEA, Color("174964"))
			CourtEffects.field(self, _id, _radius, _elapsed, p)
		&"sanctuary":
			_sanctuary(p)
		&"guard":
			_guard(p)
		&"shield_bash":
			_bash(p)
		&"frost_ring":
			_frost(p)
		&"meteor":
			_meteor(_progress if _progress >= 0.0 else p)
		&"meteor_impact":
			_impact(p)
		&"still_air_stop":
			_still_air_stop(p)


func _rim(color: Color, shadow: Color) -> void:
	PixelFX.ring(self, _radius * 0.5, _radius, Color(color, 0.06))
	PixelFX.ring(self, _radius - 2, 4, shadow)
	PixelFX.ring(self, _radius - 1, 2, color)


func _sanctuary(p: float) -> void:
	modulate.a = minf(1.0, (1.0 - p) * 12.0)
	_rim(MINT, Color("174964"))
	# A pool ripples out once a second. The two sprouts stay on the boundary.
	var beat := fmod(_elapsed, 1.0)
	PixelFX.ring(self, _radius * (0.62 + beat * 0.36), 2, Color(MINT, 0.6 * (1.0 - beat)))
	for side in [-1, 1]:
		CourtIcon.draw_spell(self, _id, Vector2(0, side * _radius), 2)
	for i in 4:
		var rise := fmod(beat + (i % 2) * 0.5, 1.0)
		var point := Vector2.from_angle(PI * (0.25 + 0.5 * i)) * (_radius * 0.7)
		point.y += 12 - 24 * rise
		PixelFX.cross(self, point, MINT, minf(1.0, sin(rise * PI) * 2.0))


func _guard(p: float) -> void:
	modulate.a = minf(1.0, (1.0 - p) * 10.0)
	_rim(BLUE, Color("243d89"))
	# Light the studs in sequence between the two flanking shields.
	for i in 4:
		var angle := i * PI / 2.0
		var point := Vector2.from_angle(angle) * _radius
		if i % 2 == 0:
			CourtIcon.draw_spell(self, _id, point.snapped(GRID), 2)
		else:
			for x in range(-16, 18, 8):
				var bar := Rect2(point.round() + Vector2(x - 2, -4), Vector2(4, 8))
				draw_rect(bar.grow(2), Color("243d89"))
				draw_rect(bar, GOLD if x == 0 else BLUE)
		for j in range(1, 6):
			var axis := Vector2.from_angle(angle + PI * j / 12.0)
			var stud := Rect2((axis * (_radius - 8)).snapped(GRID) - GRID, GRID * 2)
			draw_rect(stud.grow(2), Color("243d89"))
			draw_rect(stud, GOLD if int(_elapsed * 8) % 5 == j - 1 else BLUE)


func _bash(p: float) -> void:
	modulate.a = minf(1.0, (1.0 - p) * 3.0)
	# There is no aim vector on a hit. Paired shock marks fly out from contact.
	var distance := 18 + snappedf(52 * ease(p, 0.5), 2.0)
	for i in 4:
		var axis := Vector2.from_angle(i * PI / 2)
		for gap: int in [0, 12]:
			for border in [2, 0]:
				for j in range(-8, 10, 2):
					var at := axis * (distance + gap - absi(j)) + axis.orthogonal() * j
					var color := GOLD if gap else BLUE
					draw_rect(Rect2(at.round() - GRID, GRID * 2).grow(border),
						PixelFX.INK if border else color)
	# A short white-hot contact spark gives way to the displaced enemy.
	if p < 0.32:
		_glint(Vector2.ZERO, GOLD, 16)
	for i in 4:
		var axis := Vector2.from_angle(PI * (i * 0.5 + 0.25))
		_glint(axis * (distance - 8), GOLD, 6)


func _frost(p: float) -> void:
	modulate.a = minf(1.0, (1.0 - p) * 3.0)
	var front := _radius * ease(minf(1.0, p * 1.6), 0.45)
	PixelFX.ring(self, front, 6, Color("174964"))
	PixelFX.ring(self, front, 2, FrostShell.ICE_DARK)
	for i in 8:
		var axis := Vector2.from_angle(i * PI / 4)
		var point := (axis * (front - 4)).snapped(GRID)
		# Alternate tall crowns with single splinters at the wave front.
		if i % 2 == 0:
			_shard(point - Vector2(10, 0), 12)
			_shard(point + Vector2(10, 0), 12)
		_shard(point, 20 if i % 2 == 0 else 14)
		_glint(axis.rotated(PI / 8) * front * 0.78, FrostShell.ICE, 6)


func _shard(base: Vector2, height: int) -> void:
	for border in [2, 0]:
		for y in range(0, height, 2):
			var half := 6 - 2 * floori(y * 3.0 / height)
			var row := Rect2(base + Vector2(-half, -y), Vector2(half * 2, 2))
			draw_rect(row.grow(border), PixelFX.INK if border else FrostShell.ICE)
			if not border:
				draw_rect(Rect2(base + Vector2(0, -y), Vector2(half, 2)), FrostShell.ICE_DARK)


func _meteor(p: float) -> void:
	_rim(VIOLET, Color("4a3381"))
	# Four lights on the rim. Small pieces of the rock spiral into its shadow.
	for i in 4:
		var axis := Vector2.from_angle(PI * (i * 0.5 + 0.25))
		_glint(axis * (_radius - 2), VIOLET, 10)
		var orbit := axis.rotated(PI * p) * (_radius - 16) * (1.0 - p)
		_chip(orbit, PixelFX.SEA)
		_chip(orbit.rotated(0.25), VIOLET)
	var stone := (Vector2(80, -104) * (1.0 - p * p)).snapped(GRID)
	for i in 3:
		var start := stone + Vector2(8 + 6 * i, -16 + 4 * i)
		for j in range(0, 24 - 6 * i, 2):
			var at := start + Vector2(j, -j)
			var color := PixelFX.SEA if i == 1 else VIOLET
			draw_rect(Rect2(at, Vector2(2, 4)), color)
	CourtIcon.draw_spell(self, _id, stone, 2)


func _impact(p: float) -> void:
	modulate.a = minf(1.0, (1.0 - p) * 2.0)
	var front := _radius * ease(p, 0.4)
	PixelFX.ring(self, front, 10, Color("4a3381"))
	PixelFX.ring(self, front, 4, VIOLET)
	PixelFX.ring(self, front * 0.66, 2, PixelFX.SEA)
	for i in 8:
		var axis := Vector2.from_angle(i * PI / 4)
		_glint(axis * front, PixelFX.LIGHT, 10 if i % 2 else 6)
		_chip(axis.rotated(PI / 8) * front * 0.8, VIOLET)


func _still_air_stop(p: float) -> void:
	modulate.a = 1.0 - p
	PixelFX.ring(self, 6 + 16 * p, 4, PixelFX.INK)
	PixelFX.ring(self, 6 + 16 * p, 2, Color.WHITE)
	_glint(Vector2.ZERO, Color("b8dcff"), 8)


func _chip(point: Vector2, color: Color) -> void:
	var rect := Rect2(point.snapped(GRID) - GRID, GRID * 2)
	draw_rect(rect.grow(2), PixelFX.INK)
	draw_rect(rect, color)


func _glint(point: Vector2, color: Color, length: int) -> void:
	point = point.snapped(GRID)
	for border in [2, 0]:
		var tint := PixelFX.INK if border else color
		for y in range(-length, length, 2):
			var half := maxi(2, length - 2 * absi(y + 1))
			var row := Rect2(point + Vector2(-half, y), Vector2(half * 2, 2))
			draw_rect(row.grow(border), tint)
	draw_rect(Rect2(point - GRID, GRID * 2), Color("fff4d6"))
