class_name QuestionGenerator
extends RefCounted
## Pure question logic: builds a question (text + answer) for a difficulty
## level and the 4 answer choices shown on the buttons. No UI dependencies,
## which keeps the rules easy to test and to tweak.

## Operators available per preset difficulty (0 Beginner .. 3 Hard).
## Difficulty 4 is Custom and uses the player's own operator selection.
const DIFF_OPS := {
	0: ["+", "-"],
	1: ["+", "-", "x"],
	2: ["+", "-", "x", "/"],
	3: ["+", "-", "x", "/", "+", "x"],
}
const OP_SYMBOLS: Array[String] = ["+", "-", "x", "/"]


## Returns {"text": "6 + 5 = ?", "answer": 11} following the rules of the
## given difficulty and, for Custom mode, the enabled operators/digit count.
static func generate(difficulty: int, custom_ops: Array[bool], custom_digits: int) -> Dictionary:
	if difficulty == 4:
		# Custom mode: operators and digit count come from the settings.
		var enabled: Array[String] = []
		for i in range(4):
			if custom_ops[i]:
				enabled.append(OP_SYMBOLS[i])
		if enabled.is_empty():
			enabled = ["+"]
		var op := enabled[randi() % enabled.size()]
		return _question_custom(op, custom_digits)
	var ops: Array = DIFF_OPS[difficulty]
	var op := str(ops[randi() % ops.size()])
	return _question_preset(difficulty, op)


## Builds 4 shuffled answer choices: the correct answer plus 3 close
## distractors. Distractor distance scales up for large answers.
static func make_choices(answer: int) -> Array[int]:
	var options: Array[int] = [answer]
	var scale_step := 2 if answer > 40 else 1
	var offsets: Array[int] = [1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 10, -10, 7, -7]
	offsets.shuffle()
	for off in offsets:
		if options.size() >= 4:
			break
		var cand := answer + off * scale_step
		if cand >= 0 and not options.has(cand):
			options.append(cand)
	var guard := 1
	while options.size() < 4:
		var cand2 := answer + guard
		if not options.has(cand2):
			options.append(cand2)
		guard += 1
	options.shuffle()
	return options


## A random integer with exactly `digits` digits: 1 -> 1-9, 2 -> 10-99, 3 -> 100-999.
static func _rand_digits(digits: int) -> int:
	var lo := int(pow(10.0, float(digits - 1)))
	var hi := int(pow(10.0, float(digits))) - 1
	return randi_range(lo, hi)


static func _question_preset(level: int, op: String) -> Dictionary:
	# level: 0 Beginner (kindergarten), 1 Easy, 2 Medium, 3 Hard
	var a := 0
	var b := 0
	var ans := 0
	match op:
		"+":
			if level == 0: # Beginner: single digits only, e.g. 6 + 5
				a = randi_range(1, 9)
				b = randi_range(1, 9)
			elif level == 1:
				a = randi_range(1, 10)
				b = randi_range(1, 10)
			elif level == 2:
				a = randi_range(6, 60)
				b = randi_range(3, 40)
			else:
				a = randi_range(25, 250)
				b = randi_range(15, 180)
			ans = a + b
		"-":
			if level == 0: # Beginner: single digits, result never negative (e.g. 2 - 1)
				a = randi_range(1, 9)
			elif level == 1:
				a = randi_range(2, 12)
			elif level == 2:
				a = randi_range(10, 90)
			else:
				a = randi_range(40, 300)
			b = randi_range(1, a)
			ans = a - b
		"x":
			if level == 1:
				a = randi_range(2, 5)
				b = randi_range(2, 5)
			elif level == 2:
				a = randi_range(3, 9)
				b = randi_range(3, 9)
			else:
				a = randi_range(6, 15)
				b = randi_range(6, 12)
			ans = a * b
		"/":
			var result := randi_range(2, 9) if level == 2 else randi_range(3, 12)
			b = randi_range(2, 9) if level == 2 else randi_range(3, 12)
			a = b * result
			ans = result
	return {"text": "%d %s %d = ?" % [a, op, b], "answer": ans}


static func _question_custom(op: String, digits: int) -> Dictionary:
	var a := 0
	var b := 0
	var ans := 0
	var d := digits
	match op:
		"+":
			a = _rand_digits(d)
			b = _rand_digits(d)
			ans = a + b
		"-":
			a = _rand_digits(d)
			b = randi_range(1, a) # result never negative
			ans = a - b
		"x":
			a = _rand_digits(d)
			b = randi_range(2, 9) if d <= 2 else randi_range(2, 4)
			ans = a * b
		"/":
			var result := _rand_digits(d)
			b = randi_range(2, 9)
			a = b * result
			ans = result
	return {"text": "%d %s %d = ?" % [a, op, b], "answer": ans}
