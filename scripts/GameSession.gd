extends Node
## Global score / multiplier / run state.
## Mirrors the role of GameSession.cs in the original Unity build.

signal score_changed(score: int, multiplier: int)
signal game_over
signal exp_changed(current_exp: int, required_exp: int, level: int)
signal leveled_up(level: int)
## Something was shot down.
signal scored

const _SAVE_PATH := "user://hs.dat"
const MULT_DECAY_TIME := 4.5
## Kills to the first level, and how many more each later level takes.
const FIRST_LEVEL := 45
const LEVEL_STEP := 60

var current_score: int = 0
var high_score: int = 0
var multiplier: int = 1
var is_running: bool = true

var exp: int = 0
var level: int = 0
var _exp_required: int = FIRST_LEVEL
## How fast an Evolve ship learns, and what is left over from the last kill.
var exp_rate: float = 1.0
var _exp_part: float = 0.0

var _mult_timer: float = 0.0
var _mult_part: float = 0.0

func _ready() -> void:
	_load_high_score()

func _process(delta: float) -> void:
	if not is_running or multiplier <= 1:
		return
	_mult_timer += delta
	if _mult_timer >= MULT_DECAY_TIME:
		_mult_timer = 0.0
		multiplier = max(1, multiplier - 1)
		score_changed.emit(current_score, multiplier)

func reset() -> void:
	current_score = 0
	multiplier = 1
	is_running = true
	_mult_timer = 0.0
	_mult_part = 0.0
	exp = 0
	level = 0
	exp_rate = 1.0
	_exp_part = 0.0
	_exp_required = _needed(0)
	score_changed.emit(current_score, multiplier)
	exp_changed.emit(0, _exp_required, 0)

## `lesson` is what the kill is worth towards the next level.
func add_points(points: int, lesson: int = 1) -> void:
	if not is_running:
		return
	current_score += points * multiplier
	# Evolve keeps its own best, and the game playing itself behind a menu has none.
	if current_score > high_score and not Evolve.on and not Main.demo_mode:
		high_score = current_score
		_save_high_score()
	score_changed.emit(current_score, multiplier)
	scored.emit()
	_exp_part += lesson * exp_rate
	_add_exp(int(_exp_part))
	_exp_part -= int(_exp_part)

## Kills to the level after `from`. Evolve levels come much quicker.
func _needed(from: int) -> int:
	if Evolve.on:
		return roundi(15.0 + 10.0 * from + 0.8 * from * from)
	return FIRST_LEVEL + from * LEVEL_STEP

## Set how many kills the next level takes.
func bar(kills: int) -> void:
	_exp_required = kills
	exp_changed.emit(exp, _exp_required, level)

func _add_exp(amount: int) -> void:
	exp += amount
	if exp >= _exp_required:
		exp -= _exp_required
		level += 1
		_exp_required = _needed(level)
		leveled_up.emit(level)
	exp_changed.emit(exp, _exp_required, level)

func bump_multiplier() -> void:
	_mult_timer = 0.0
	# The higher it is, the more bits the next step takes.
	# Evolve's crowds leave several times as many.
	_mult_part += 1.0 / (1.0 + multiplier * (0.45 if Evolve.on else 0.08))
	if _mult_part < 1.0:
		return
	_mult_part -= 1.0
	multiplier = mini(multiplier + 1, 99)
	score_changed.emit(current_score, multiplier)

func end_run() -> void:
	if not is_running:
		return
	is_running = false
	game_over.emit()

func _save_high_score() -> void:
	var f := FileAccess.open(_SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_64(high_score)

func _load_high_score() -> void:
	var f := FileAccess.open(_SAVE_PATH, FileAccess.READ)
	if f:
		high_score = f.get_64()
