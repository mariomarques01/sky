extends Area3D

@export var launch_speed := 14.0
## Zero ou mais fixa a mira e mantém o arco do voo. Negativo conserva a mira oscilante.
@export var fixed_angle := -1.0
## Atraso do disparo automático. Zero aguarda o botão Pulo.
@export var auto_fire := 0.0

var ride_time := 0.0

const RECOIL_TIME := 0.26
const FLASH_TIME := 0.13

var clock := 0.0
var shot_age := RECOIL_TIME
var barrel_launcher := false
var rider: Node3D
var shot_direction := 1.0

@onready var carriage: Node3D = $Carriage
@onready var muzzle: Marker3D = $Carriage/Muzzle
@onready var muzzle_flash: MeshInstance3D = $Carriage/Muzzle/MuzzleFlash
@onready var rest_position := carriage.position

func _ready() -> void:
	body_entered.connect(capture)
	update_visuals()

func capture(body: Node3D) -> void:
	if body.is_in_group("player"):
		body.enter_cannon(self)
		if body.cannon == self:
			rider = body
			ride_time = 0.0
			Audio.play(&"cannon_load")
			update_visuals()

func has_rider() -> bool:
	return is_instance_valid(rider) and rider.cannon == self

func _physics_process(dt: float) -> void:
	clock += dt
	ride_time += dt
	shot_age = minf(shot_age + dt, RECOIL_TIME)
	update_visuals()

func aim_angle() -> float:
	if fixed_angle >= 0.0:
		return deg_to_rad(fixed_angle)
	return deg_to_rad(45.0 + 30.0 * sin(clock * 1.8))

func update_visuals() -> void:
	var recoil := pow(1.0 - shot_age / RECOIL_TIME, 2.0)
	var direction := 1.0
	if shot_age < RECOIL_TIME:
		direction = shot_direction
	elif barrel_launcher and not has_rider():
		direction = -1.0
	# The mesh is a single piece, so pitch gently around the wheel axle.
	carriage.rotation.y = PI if direction < 0.0 else 0.0
	var pitch := (aim_angle() - deg_to_rad(45.0)) * 0.45 if direction > 0.0 else 0.0
	carriage.rotation.z = pitch + recoil * 0.10
	carriage.position = rest_position + Vector3(-direction * 0.22 * recoil, 0.05 * recoil, 0)
	muzzle_flash.visible = shot_age < FLASH_TIME
	if muzzle_flash.visible:
		var remaining := 1.0 - shot_age / FLASH_TIME
		muzzle_flash.scale = Vector3(remaining, 1.9 * remaining, remaining)

func launch_velocity() -> Vector3:
	var direction := global_transform.basis * Vector3(cos(aim_angle()), sin(aim_angle()), 0)
	return direction.normalized() * launch_speed

func is_guided() -> bool:
	return fixed_angle >= 0.0

func ready_to_autofire() -> bool:
	return auto_fire > 0.0 and ride_time >= auto_fire

func fire() -> Vector3:
	Audio.play(&"cannon", -3.0)
	shot_direction = 1.0
	shot_age = 0.0
	update_visuals()
	return launch_velocity()

func launch_barrel(barrel: RigidBody3D) -> void:
	# Aim first so the projectile uses the muzzle transform before recoil.
	shot_direction = -1.0
	shot_age = RECOIL_TIME
	update_visuals()
	Audio.play_near(&"cannon", global_position, -9.0)
	barrel.source_cannon = self
	barrel.global_position = muzzle.global_position
	barrel.linear_velocity = muzzle.global_basis.y.normalized() * 4.8
	shot_age = 0.0
	update_visuals()
