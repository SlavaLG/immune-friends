extends "res://scripts/workers/core_simulation.gd"
func _init():
	super()
	physics=preload("res://scripts/workers/worker_physics.gd").new()
	electricity=preload("res://scripts/workers/worker_electricity.gd").new()

func start_projectiles(bodies,items,config):
	physics.web_kernel.local_projectile_start(bodies,items,config)

func next_projectiles(changed,alive,tag,extra):
	return physics.web_kernel.local_projectile_next(changed,alive,tag,extra,particles.size())
