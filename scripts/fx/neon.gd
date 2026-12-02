extends Node2D

@export var hover_amplitude: float = 2.0
@export var hover_speed: float = 2.4
@export var flicker_enabled: bool = false
@export var min_alpha: float = 0.82

var _base_pos: Vector2
var _time: float = 0.0


func _ready() -> void:
	_base_pos = position
	if flicker_enabled:
		var tween := create_tween().set_loops()
		tween.tween_property(self, "modulate:a", min_alpha, 0.9)
		tween.tween_property(self, "modulate:a", 1.0, 0.9)


func _process(delta: float) -> void:
	if hover_amplitude > 0.0:
		_time += delta * hover_speed
		position.y = _base_pos.y + sin(_time) * hover_amplitude
