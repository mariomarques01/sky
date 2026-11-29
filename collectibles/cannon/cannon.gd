extends Area3D

@export var launch_speed := 14.0

const RECOIL_TIME := 0.26
const FLASH_TIME := 0.13

var clock := 0.0
var shot_age := RECOIL_TIME

@onready var carriage: Node3D = $Carriage
@onready var muzzle_flash: MeshInstance3D = $Carriage/MuzzleFlash
@onready var rest_position := carriage.position

func _ready() -> void:
	body_entered.connect(capture)
	update_visuals()

func capture(body: Node3D) -> void:
	if body.is_in_group("player"):
		body.enter_cannon(self)

func _physics_process(dt: float) -> void:
	clock += dt
	shot_age = minf(shot_age + dt, RECOIL_TIME)
	update_visuals()

func aim_angle() -> float:
	return deg_to_rad(45.0 + 30.0 * sin(clock * 1.8))

func update_visuals() -> void:
	var recoil := pow(1.0 - shot_age / RECOIL_TIME, 2.0)
	# The mesh is a single piece, so pitch gently around the wheel axle.
	carriage.rotation.z = (aim_angle() - deg_to_rad(45.0)) * 0.45 + recoil * 0.10
	carriage.position = rest_position + Vector3(-0.22 * recoil, 0.05 * recoil, 0)
	muzzle_flash.visible = shot_age < FLASH_TIME
	if muzzle_flash.visible:
		var remaining := 1.0 - shot_age / FLASH_TIME
		muzzle_flash.scale = Vector3(remaining, 1.9 * remaining, remaining)

func launch_velocity() -> Vector3:
	var direction := global_transform.basis * Vector3(cos(aim_angle()), sin(aim_angle()), 0)
	return direction.normalized() * launch_speed

func fire() -> Vector3:
	shot_age = 0.0
	update_visuals()
	return launch_velocity()
