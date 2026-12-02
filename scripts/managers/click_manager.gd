class_name ClickManager
extends Node2D

var input_blocked: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked or get_tree().paused:
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return

	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return

	var pos := get_global_mouse_position()
	var q := PhysicsPointQueryParameters2D.new()
	q.position = pos
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.collision_mask = 1 << 3 # Layer 4 = clickable

	var hits := get_world_2d().direct_space_state.intersect_point(q, 4)
	for hit in hits:
		var area: Node = hit.collider
		var obj: Node = area.get_parent() if area else null
		if obj and obj.has_method("diklik"):
			obj.diklik(player)
			get_viewport().set_input_as_handled()
			return

	if player.has_method("pergi_ke"):
		player.pergi_ke(pos)
		get_viewport().set_input_as_handled()
