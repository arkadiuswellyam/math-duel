class_name CharacterDef
extends Resource
## Data for one playable character. Instances live as .tres files in
## data/characters/ and can be tweaked in the Inspector.

## Shown in the HUD and on the character select cards.
@export var display_name: String = ""
## Optional subtitle shown under the name on the select card.
@export var subtitle: String = ""
## Sprite sheet with 5 poses in order: standby, attack, hurt, win, KO.
@export var sheet_path: String = ""
## Pose indices (0 standby, 1 attack, 2 hurt, 3 win, 4 KO) whose artwork faces
## the wrong way and must be flipped horizontally so the character always
## faces right. In the current artwork only the KO pose needs the flip.
@export var flips: PackedInt32Array = PackedInt32Array()
