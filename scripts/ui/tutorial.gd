extends Control

signal tutorial_selesai

@onready var start_button: Button = %StartButton


func _ready() -> void:
	start_button.pressed.connect(func(): tutorial_selesai.emit())
