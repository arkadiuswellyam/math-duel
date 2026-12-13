class_name CpuCatalog
extends RefCounted
## Registry of every CPU boss level definition, in ladder order.
## Winning a level unlocks the next one.

const _DEFS: Array = [
	preload("res://data/cpu_levels/level_1.tres"),
	preload("res://data/cpu_levels/level_2.tres"),
	preload("res://data/cpu_levels/level_3.tres"),
]


static func all() -> Array[CpuLevelDef]:
	var out: Array[CpuLevelDef] = []
	out.assign(_DEFS)
	return out
