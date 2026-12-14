class_name CharacterCatalog
extends RefCounted
## Registry of every playable character definition, in select-screen order.

const _DEFS: Array = [
	preload("res://data/characters/cheris.tres"),
	preload("res://data/characters/tian.tres"),
	preload("res://data/characters/aruna.tres"),
	preload("res://data/characters/mika.tres"),
	preload("res://data/characters/kinseey.tres"),
	preload("res://data/characters/mima.tres"),
	preload("res://data/characters/sera.tres"),
]


static func all() -> Array[CharacterDef]:
	var out: Array[CharacterDef] = []
	out.assign(_DEFS)
	return out
