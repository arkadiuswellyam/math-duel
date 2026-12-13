class_name BattleEffects
extends Node2D
## Visual effects for the duel world: screen shake, floating damage numbers,
## dust puffs, and confetti. Attach as a child of the world node (spawned dust
## and confetti use world coordinates); damage text goes to a CanvasLayer so
## it stays readable above the fighters.

var _world: Node2D
var _text_layer: CanvasLayer
var _shake_left := 0.0
var _shake_dur := 0.1
var _shake_amt := 0.0
var _world_base := Vector2.ZERO # world position produced by the viewport fit; shake offsets from here


## Wires the world node to shake and the layer that receives damage text.
func setup(world: Node2D, text_layer: CanvasLayer) -> void:
	_world = world
	_text_layer = text_layer


## Updates the resting world position (called on viewport resize/fit).
func set_world_base(v: Vector2) -> void:
	_world_base = v
	if _world != null and _shake_left <= 0.0:
		_world.position = _world_base


func shake(dur: float, amt: float) -> void:
	_shake_dur = dur
	_shake_left = dur
	_shake_amt = amt


func _process(delta: float) -> void:
	if _shake_left <= 0.0 or _world == null:
		return
	_shake_left -= delta
	var k := clampf(_shake_left / maxf(_shake_dur, 0.001), 0.0, 1.0)
	var amt := _shake_amt * k
	_world.position = _world_base + Vector2(randf_range(-amt, amt), randf_range(-amt, amt))
	if _shake_left <= 0.0:
		_world.position = _world_base


func spawn_damage_text(pos: Vector2, damage: int, critical: bool, by_player: bool) -> void:
	var col := Color(1.0, 0.75, 0.2) if by_player else Color(1.0, 0.45, 0.4)
	var l := UiTheme.make_label("-%d" % damage, 66 if critical else 54, col)
	l.size = Vector2(240, 80)
	l.position = pos - Vector2(120, 70)
	l.pivot_offset = Vector2(120, 40)
	l.scale = Vector2(0.5, 0.5)
	_text_layer.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 78.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


func spawn_dust(pos: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		pts.append(Vector2(cos(a) * 52.0, sin(a) * 13.0))
	var dust := Polygon2D.new()
	dust.polygon = pts
	dust.color = Color(1, 1, 1, 0.45)
	dust.position = pos
	add_child(dust)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(dust, "scale", Vector2(1.7, 1.4), 0.4)
	tw.tween_property(dust, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(dust.queue_free)


func spawn_confetti(origin: Vector2) -> void:
	var colors: Array[Color] = [
		Color(1, 0.3, 0.3), Color(1, 0.85, 0.25), Color(0.3, 0.9, 0.4),
		Color(0.35, 0.6, 1), Color(1, 0.55, 0.2), Color(0.85, 0.45, 1)]
	for i in range(28):
		var piece := Polygon2D.new()
		piece.polygon = PackedVector2Array([
			Vector2(-5, -8), Vector2(5, -8), Vector2(5, 8), Vector2(-5, 8)])
		piece.color = colors[i % colors.size()]
		piece.position = origin
		piece.rotation = randf_range(0.0, TAU)
		add_child(piece)
		var dx := randf_range(-280.0, 280.0)
		var up := randf_range(-240.0, -120.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(piece, "position", origin + Vector2(dx * 0.7, up), 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(piece, "rotation", piece.rotation + randf_range(-4.0, 4.0), 0.45)
		tw.chain()
		tw.tween_property(piece, "position", origin + Vector2(dx, randf_range(80.0, 220.0)), 0.75) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(piece, "modulate:a", 0.0, 0.75)
		tw.tween_callback(piece.queue_free)
