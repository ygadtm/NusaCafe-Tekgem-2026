class_name Order
extends RefCounted

const SERVICE_TIME := 60.0

var id: int = 0
var table: Node = null
var table_number: int = 1
var dish: Dish = null
var servings: int = 1
var state: String = "waiting_prep" # waiting_prep, preparing, ready, picked_up, delivered, cancelled
var time_left: float = SERVICE_TIME
var cook_time_total: float = 15.0
var cook_time_elapsed: float = 0.0
var counter_slot: int = -1


func hitung_bintang() -> int:
	if time_left > 30.0:
		return 5
	if time_left > 20.0:
		return 4
	if time_left > 10.0:
		return 3
	if time_left > 5.0:
		return 2
	return 1


func is_terlambat() -> bool:
	return time_left <= 0.0


func to_ticket_dict() -> Dictionary:
	return {
		"id": id,
		"table": table_number,
		"item": "%s (x%d)" % [dish.nama, servings] if servings > 1 else dish.nama,
		"time_left": maxf(time_left, 0.0),
		"state": state,
	}
