extends "res://collectibles/items/item.gd"

var clock := 0.0
@onready var glow := $Aura.get_active_material(0) as StandardMaterial3D

func _process(dt: float) -> void:
	clock += dt
	$Visual.rotation.y += dt * 4.0
	$Visual.position.y = .1 * sin(clock * 4.0)
	glow.albedo_color = Color.from_hsv(fposmod(clock * .8, 1.0), .65, 1.0)
