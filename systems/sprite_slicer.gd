class_name SpriteSlicer
extends RefCounted
## Stateless image utilities for cutting multi-pose sprite sheets into
## per-pose textures. All functions are static and operate on raw Images.


## Cuts a sprite sheet into per-pose textures based on transparent columns.
## `expected` is the pose count. When the transparent-column clustering does
## not yield exactly `expected` clusters, the sheet is split into equal parts
## with each boundary snapped to the emptiest nearby column, so the cut falls
## into the gap between poses. With `clean`, stray pixels from neighboring
## poses are removed (see keep_largest_component); `keep_enclosing` also keeps
## separate components whose bounding box encloses the main body (the bubble
## ring around a hurt character).
static func slice_sheet(path: String, expected := 3, min_gap := 48, clean := false, keep_enclosing := false) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	var tex := load(path) as Texture2D
	if tex == null:
		return result
	var img := tex.get_image()
	if img == null:
		return result
	var w := img.get_width()
	var h := img.get_height()
	var col_has: Array[bool] = []
	col_has.resize(w)
	var col_counts: Array[int] = []
	col_counts.resize(w)
	for x in range(w):
		var cnt := 0
		for y in range(0, h, 3):
			if img.get_pixel(x, y).a > 0.04:
				cnt += 1
		col_counts[x] = cnt
		col_has[x] = cnt > 0
	var clusters: Array[Vector2i] = []
	var start := -1
	var last := -1
	var gap := 0
	for x in range(w):
		if col_has[x]:
			if start == -1:
				start = x
			last = x
			gap = 0
		elif start != -1:
			gap += 1
			if gap >= min_gap: # wide gap between poses; small splashes on a pose do not split it
				clusters.append(Vector2i(start, last))
				start = -1
				last = -1
				gap = 0
	if start != -1:
		clusters.append(Vector2i(start, last))
	if clusters.size() != expected:
		# Fallback: split into `expected` equal parts, but snap every boundary to
		# the emptiest column near the ideal cut so it lands in the gap between
		# poses instead of slicing a pose or carrying over a neighbor fragment.
		clusters.clear()
		var bounds: Array[int] = [0]
		for i in range(1, expected):
			var ideal := i * w / expected
			var lo := maxi(bounds[i - 1] + 8, ideal - 40)
			var hi := mini(w - 8, ideal + 40)
			var best_x := ideal
			var best_n := 1 << 30
			for x in range(lo, hi + 1):
				if col_counts[x] < best_n:
					best_n = col_counts[x]
					best_x = x
			bounds.append(best_x)
		bounds.append(w)
		for i in range(expected):
			clusters.append(Vector2i(bounds[i], bounds[i + 1] - 1))
	for c in clusters:
		var x0 := maxi(0, c.x - 4)
		var x1 := mini(w - 1, c.y + 4)
		var region := img.get_region(Rect2i(x0, 0, x1 - x0 + 1, h))
		var used := region.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			var frame_img := region.get_region(used)
			if clean:
				keep_largest_component(frame_img, keep_enclosing)
			result.append(ImageTexture.create_from_image(frame_img))
	return result


## Removes every pixel that is not part of the main character body (largest
## alpha component on a step-2 grid, 8-way connectivity): fragments of
## neighboring poses and detached effects are discarded, while body parts
## that touch each other stay intact. With `keep_enclosing`, separate
## components whose bounding box encloses the body (the bubble ring on the
## hurt pose) are kept as well.
static func keep_largest_component(img: Image, keep_enclosing := false) -> void:
	if img == null:
		return
	var step := 2
	var gw := maxi(img.get_width() / step, 1)
	var gh := maxi(img.get_height() / step, 1)
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var comps: Array = [] # each alpha component: {"cells": [...], "bbox": Rect2i}
	var best_i := -1
	var best_count := 0
	var stack: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	for gy in range(gh):
		for gx in range(gw):
			var idx := gy * gw + gx
			if seen[idx] == 1:
				continue
			seen[idx] = 1
			if img.get_pixel(gx * step, gy * step).a <= 0.04:
				continue
			stack.clear()
			stack.append(Vector2i(gx, gy))
			var cells: Array[int] = [idx]
			var minx := gx
			var maxx := gx
			var miny := gy
			var maxy := gy
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				minx = mini(minx, c.x)
				maxx = maxi(maxx, c.x)
				miny = mini(miny, c.y)
				maxy = maxi(maxy, c.y)
				for d in dirs:
					var n: Vector2i = c + d
					if n.x < 0 or n.y < 0 or n.x >= gw or n.y >= gh:
						continue
					var ni: int = n.y * gw + n.x
					if seen[ni] == 1:
						continue
					seen[ni] = 1
					if img.get_pixel(n.x * step, n.y * step).a > 0.04:
						stack.append(n)
						cells.append(ni)
			comps.append({"cells": cells, "bbox": Rect2i(minx, miny, maxx - minx + 1, maxy - miny + 1)})
			if cells.size() > best_count:
				best_count = cells.size()
				best_i = comps.size() - 1
	if best_i < 0:
		return
	var keep := PackedByteArray()
	keep.resize(gw * gh)
	for ci in comps[best_i].cells:
		keep[ci] = 1
	if keep_enclosing:
		var best_bbox: Rect2i = comps[best_i].bbox
		for j in range(comps.size()):
			if j == best_i:
				continue
			var bb: Rect2i = comps[j].bbox
			if bb.position.x <= best_bbox.position.x and bb.position.y <= best_bbox.position.y \
				and bb.end.x >= best_bbox.end.x and bb.end.y >= best_bbox.end.y:
				for ci in comps[j].cells:
					keep[ci] = 1
	# Dilate by one cell so anti-aliased body edges are not cut off harshly.
	var dil := PackedByteArray(keep)
	for gy in range(gh):
		for gx in range(gw):
			if keep[gy * gw + gx] == 1:
				for d in dirs:
					var nx := gx + d.x
					var ny := gy + d.y
					if nx >= 0 and ny >= 0 and nx < gw and ny < gh:
						dil[ny * gw + nx] = 1
	var transparent := Color(0, 0, 0, 0)
	for y in range(img.get_height()):
		var cy := mini(y / step, gh - 1)
		for x in range(img.get_width()):
			if dil[cy * gw + mini(x / step, gw - 1)] == 0:
				img.set_pixel(x, y, transparent)


## Bounding box of the actual character body in a frame: the largest alpha
## component on a step-3 grid. Effects such as splashes, sweat drops, dizzy
## spirals, and faint compression noise that inflate the crop do not count.
static func char_bbox(img: Image) -> Rect2i:
	if img == null:
		return Rect2i()
	var step := 3
	var gw := maxi(img.get_width() / step, 1)
	var gh := maxi(img.get_height() / step, 1)
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var best_count := 0
	var best := Rect2i()
	var stack: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for gy in range(gh):
		for gx in range(gw):
			var idx := gy * gw + gx
			if seen[idx] == 1:
				continue
			seen[idx] = 1
			if img.get_pixel(gx * step, gy * step).a <= 0.04:
				continue
			stack.clear()
			stack.append(Vector2i(gx, gy))
			var count := 0
			var minx := gx
			var maxx := gx
			var miny := gy
			var maxy := gy
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				count += 1
				minx = mini(minx, c.x)
				maxx = maxi(maxx, c.x)
				miny = mini(miny, c.y)
				maxy = maxi(maxy, c.y)
				for d in dirs:
					var n: Vector2i = c + d
					if n.x < 0 or n.y < 0 or n.x >= gw or n.y >= gh:
						continue
					var ni: int = n.y * gw + n.x
					if seen[ni] == 1:
						continue
					seen[ni] = 1
					if img.get_pixel(n.x * step, n.y * step).a > 0.04:
						stack.append(n)
			if count > best_count:
				best_count = count
				best = Rect2i(minx * step, miny * step, (maxx - minx + 1) * step, (maxy - miny + 1) * step)
	return best


## Bottom edge of the bubble ring on the hurt pose: scan downward from the
## body bottom, past the ring sides, until a long transparent gap. Stray
## effects at the bottom of the crop are ignored this way, because the crop
## height can be inflated by effects near the sheet edges.
static func bubble_bottom(img: Image, from_y: int) -> int:
	if img == null:
		return from_y
	var last := from_y
	var gap := 0
	var y := from_y
	while y < img.get_height():
		var cnt := 0
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.04:
				cnt += 1
		if cnt > 2:
			last = y
			gap = 0
		else:
			gap += 1
			if gap >= 15:
				break
		y += 1
	return last + 1
