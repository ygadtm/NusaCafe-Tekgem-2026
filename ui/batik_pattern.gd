extends Control
## Motif kawung sederhana + bingkai emas. Digambar lewat kode.

@export var cell_size := 96.0
@export var pattern_color := Color(0.88, 0.19, 0.62, 0.14)
@export var gold := Color(0.95, 0.71, 0.19)
@export var frame_margin := 28.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	_draw_truntum()
	_draw_frame()


func _draw_truntum() -> void:
	var cols := int(size.x / cell_size) + 2
	var rows := int(size.y / cell_size) + 2
	for y in rows:
		for x in cols:
			var offset := cell_size * 0.5 if y % 2 == 1 else 0.0
			var c := Vector2(x * cell_size + offset, y * cell_size)
			_draw_star(c, cell_size * 0.18)


func _draw_star(center: Vector2, radius: float) -> void:
	for i in 4:
		var angle := i * PI / 4.0
		var dir := Vector2(cos(angle), sin(angle)) * radius
		draw_line(center - dir, center + dir, pattern_color, 2.0)
	draw_circle(center, 2.5, pattern_color)


func _draw_frame() -> void:
	var outer := Rect2(Vector2(frame_margin, frame_margin), size - Vector2(frame_margin, frame_margin) * 2.0)
	var inner := outer.grow(-10.0)
	draw_rect(outer, gold, false, 4.0)
	draw_rect(inner, Color(gold, 0.6), false, 2.0)
	for corner in [outer.position, Vector2(outer.end.x, outer.position.y), Vector2(outer.position.x, outer.end.y), outer.end]:
		_draw_diamond(corner, 16.0)


func _draw_diamond(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array([
		center + Vector2(0, -radius),
		center + Vector2(radius, 0),
		center + Vector2(0, radius),
		center + Vector2(-radius, 0),
	])
	draw_colored_polygon(points, gold)
	draw_circle(center, radius * 0.35, Color(0.07, 0.05, 0.14))
