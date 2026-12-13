class_name CpuLevelDef
extends Resource
## Data for one CPU boss level. Instances live as .tres files in
## data/cpu_levels/ and can be tweaked in the Inspector.

## Shown on the VS intro banner and in the HUD ("LV.x NAME").
@export var display_name: String = ""
## Sprite sheet with 5 poses in order: standby, attack, hurt, win, KO.
@export var sheet_path: String = ""
## Size relative to the player fighter (1.0 = same height).
@export var size_factor: float = 1.0
## Pose indices (0 standby, 1 attack, 2 hurt, 3 win, 4 KO) whose artwork faces
## right and must be flipped horizontally so the CPU always faces left.
@export var flips: PackedInt32Array = PackedInt32Array()
