class_name Spectator
extends Node2D
## The teacher watching from the stairs behind the arena.
## Poses: 0 waiting (clipboard), 1 shocked (player got hit), 2 happy jump
## (player landed a hit). Non-sticky poses return to waiting after a delay.

const POSE_WAIT := 0
const POSE_SHOCK := 1
const POSE_HAPPY := 2
const TARGET_HEIGHT := 126.0 # smaller than a fighter (218): reads as slightly farther away, still clear

var sprite: Sprite2D
var frames: Array[Texture2D] = []
var offsets: Array[float] = []
var scale_factor := 1.0
var current_pose := POSE_WAIT
## Set by the duel screen on game over so the spectator keeps the final pose
## instead of returning to waiting.
var freeze_return := false

var _token := 0
var _busy := false


func _ready() -> void:
	name = "Spectator"
	# Small shadow under the feet.
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a) * 34.0, sin(a) * 7.0))
	shadow.polygon = pts
	shadow.color = Color(0, 0, 0, 0.2)
	shadow.position = Vector2(0, 3)
	add_child(shadow)

	sprite = Sprite2D.new()
	add_child(sprite)


## Slices the 3-pose sheet and shows the waiting pose. Call after entering
## the tree (needs the sprite from _ready).
func setup(sheet_path: String) -> void:
	frames = SpriteSlicer.slice_sheet(sheet_path)
	if frames.is_empty():
		return
	# One scale for all poses (reference: waiting pose height) keeps sizes
	# consistent; per-pose vertical offsets keep the feet planted on the root.
	var ref_h := maxf(float(frames[0].get_height()), 1.0)
	scale_factor = TARGET_HEIGHT / ref_h
	offsets.clear()
	for f in frames:
		offsets.append(-float(f.get_height()) * scale_factor * 0.5)
	set_pose(POSE_WAIT, true)


func set_pose(pose: int, sticky := false) -> void:
	if frames.is_empty() or pose < 0 or pose >= frames.size():
		return
	current_pose = pose
	_token += 1
	var token := _token
	sprite.texture = frames[pose]
	sprite.scale = Vector2(scale_factor, scale_factor)
	var base_y: float = offsets[pose]
	sprite.position.y = base_y
	if pose == POSE_HAPPY and not sticky:
		_busy = true
		var tw := create_tween()
		tw.tween_property(sprite, "position:y", base_y - 16.0, 0.18) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "position:y", base_y, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.finished.connect(func() -> void:
			if token == _token:
				_busy = false)
	if not sticky:
		_return_later(token)


func _return_later(token: int) -> void:
	await get_tree().create_timer(1.5).timeout
	if token != _token or freeze_return:
		return
	set_pose(POSE_WAIT, true)


func _process(_delta: float) -> void:
	if sprite == null or _busy or current_pose != POSE_WAIT or current_pose >= offsets.size():
		return
	var t := Time.get_ticks_msec() / 1000.0
	sprite.position.y = offsets[current_pose] + sin(t * 2.2) * 2.0
