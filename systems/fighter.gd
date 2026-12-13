class_name Fighter
extends Node2D
## One combatant on stage: ground shadow, body pivot, and a sprite driven by a
## pose set. Owns pose switching (texture, flip, scale, vertical offset) and
## idle motion, so the duel screen never manipulates sprite internals directly.
##
## Pose order in every sheet: 0 standby, 1 attack, 2 hurt, 3 win, 4 KO.

const POSE_STANDBY := 0
const POSE_ATTACK := 1
const POSE_HURT := 2
const POSE_WIN := 3
const POSE_KO := 4
const TARGET_HEIGHT := 218.0
const TURN_SQUASH := 0.8 # flatten horizontally: three-quarter turn toward the opponent

var body: Node2D
var sprite: Sprite2D
var home := Vector2.ZERO
var base_rotation := 0.0
var busy := false # an animation owns this fighter; idle bob is suspended
var celebrate := false # winner bounce shown behind the game over panel
var bob_phase := 0.0
var bounce_phase := 0.0

var frames: Array[Texture2D] = []
var frame_offsets: Array[float] = []
var frame_scales: Array[float] = []
var flips: Array[int] = []
var current_pose := POSE_STANDBY


## Slices one character sheet into a pose set: {"frames", "offsets", "scales"}.
## A single scale per character comes from the standby body height (largest
## alpha component, not the crop height) so every pose and character is
## comparable to a normal fighter; per-pose offsets align the bottom of the
## body with the ground.
static func build_pose_set(sheet_path: String, size_factor: float) -> Dictionary:
	# clean + enclosing: neighbor pose fragments are removed, the bubble ring
	# around the hurt pose (a component enclosing the body) is kept.
	var pose_frames := SpriteSlicer.slice_sheet(sheet_path, 5, 28, true, true)
	var offsets: Array[float] = []
	var scales: Array[float] = []
	if not pose_frames.is_empty():
		var bboxes: Array[Rect2i] = []
		var ref_h := 1.0
		for i in range(pose_frames.size()):
			var bb := SpriteSlicer.char_bbox(pose_frames[i].get_image())
			if bb.size.y <= 0:
				bb = Rect2i(0, 0, pose_frames[i].get_width(), pose_frames[i].get_height())
			bboxes.append(bb)
			if i == 0:
				ref_h = maxf(float(bb.size.y), 1.0)
		var sc := TARGET_HEIGHT * size_factor / ref_h
		for i in range(pose_frames.size()):
			scales.append(sc)
			var crop_h := float(pose_frames[i].get_height())
			var char_bottom := float(bboxes[i].position.y + bboxes[i].size.y)
			if i == POSE_HURT:
				char_bottom = float(SpriteSlicer.bubble_bottom(pose_frames[i].get_image(), int(char_bottom))) # bubble ring bottom rests on the ground
			var off := -(char_bottom - crop_h * 0.5) * sc
			if i == POSE_WIN:
				off -= 12.0 # win pose is mid-jump: feet lifted off the ground
			offsets.append(off)
	return {"frames": pose_frames, "offsets": offsets, "scales": scales}


## Sets home position, resting rotation, and node name. Call before or right
## after adding the fighter to the tree.
func setup(p_home: Vector2, p_base_rotation: float, node_name: String) -> void:
	name = node_name
	home = p_home
	base_rotation = p_base_rotation
	position = home


func _ready() -> void:
	# Ground shadow (does not follow the body bob).
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(28):
		var a := TAU * float(i) / 28.0
		pts.append(Vector2(cos(a) * 68.0, sin(a) * 15.0))
	shadow.polygon = pts
	shadow.color = Color(0, 0, 0, 0.25)
	shadow.position = Vector2(0, 6)
	add_child(shadow)

	body = Node2D.new()
	body.name = "Body"
	add_child(body)

	sprite = Sprite2D.new()
	body.add_child(sprite)


## Loads a pose set built by build_pose_set plus the flip list from the
## character/level definition, then shows the standby pose.
func load_pose_set(pose_set: Dictionary, p_flips: Array) -> void:
	var fr: Array = pose_set.get("frames", [])
	frames.assign(fr)
	var of: Array = pose_set.get("offsets", [])
	frame_offsets.assign(of)
	var sc: Array = pose_set.get("scales", [])
	frame_scales.assign(sc)
	flips.assign(p_flips)
	set_pose(POSE_STANDBY)


func set_pose(idx: int) -> void:
	if frames.is_empty() or idx < 0 or idx >= frames.size():
		return
	current_pose = idx
	sprite.texture = frames[idx]
	sprite.flip_h = idx in flips # poses listed in flips face the wrong way in the artwork
	var sc: float = frame_scales[idx] if idx < frame_scales.size() else 1.0
	sprite.scale = Vector2(sc * TURN_SQUASH, sc)
	sprite.position = Vector2(0, frame_offsets[idx])


## Restores the resting transform (home position, base rotation, no tint).
func reset_transform() -> void:
	position = home
	body.position = Vector2.ZERO
	body.rotation = base_rotation
	body.scale = Vector2.ONE
	sprite.modulate = Color.WHITE


func _process(_delta: float) -> void:
	if busy:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if celebrate:
		body.position.y = -absf(sin(t * 5.0 + bounce_phase)) * 22.0
	else:
		body.position.y = sin(t * 3.1 + bob_phase) * 5.0
