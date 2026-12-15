extends "res://scripts/body_physics.gd"
func _init():
	super()
	web_kernel=ClassDB.instantiate("CoreKernel")
	web_kernel.local_init(preload("res://scripts/web_physics.gd").SOURCE)

func send_materials(payload):
	web_kernel.local_materials(payload)

func solve_rows(rows,config,links):
	if rows.is_empty():return PackedFloat64Array()
	return web_kernel.local_advance(rows,config,links)
