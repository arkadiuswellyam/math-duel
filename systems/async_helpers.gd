class_name AsyncHelpers
extends RefCounted
## Small async utilities shared by screens and the autotest.


## Awaits a Tween safely, even if it already finished before being awaited
## (awaiting a `finished` signal that already fired would hang forever).
static func await_tween(tree: SceneTree, tw: Tween) -> void:
	if tw == null or not tw.is_valid():
		return
	if not tw.is_running() and tw.get_total_elapsed_time() > 0.0:
		return # already finished before the await
	var done := [false]
	tw.finished.connect(func() -> void: done[0] = true)
	while not done[0]:
		if not tw.is_valid():
			break
		await tree.process_frame


## Polls `cond` once per frame until it returns true or the timeout passes.
static func wait_until(tree: SceneTree, cond: Callable, timeout_sec := 12.0) -> bool:
	var start := Time.get_ticks_msec()
	while not cond.call():
		await tree.process_frame
		if Time.get_ticks_msec() - start > int(timeout_sec * 1000.0):
			return false
	return true
