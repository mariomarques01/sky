extends Resource

@export_group("Progressão")
@export var title := "Jardins Celestiais"
@export var completion_title := "Jardins concluídos"
@export var save_section := "Jardins"
@export var treasure_section := "JardinsTesouros"
@export var spawn := Vector3(-3, .12, 0)
@export var fall_limit := -7.0
@export var next_level: PackedScene

@export_group("Áudio")
@export var music_intro: AudioStreamWAV
@export var music_loop: AudioStreamWAV
@export var music_intensity: AudioStreamWAV
@export var ambient_wind: AudioStreamWAV
@export var ambient_water: AudioStreamWAV
@export var boss_approach_distance := 27.0
@export var water_audible_distance := 18.0

@export_group("Caminhos relativos à raiz da fase")
@export var player: NodePath
@export var camera: NodePath
@export var sun: NodePath
@export var boss: NodePath
@export var bridge_planks: NodePath
@export var butterflies: NodePath
@export var vegetation: NodePath
@export var scenery: NodePath
@export var water: NodePath
@export var primary_waterfall: NodePath
@export var cascades: NodePath
@export var cascade_spray: NodePath
@export var low_profile_hidden: Array[NodePath] = []
@export var motes: NodePath
@export var pickups: NodePath
@export var mist_parent: NodePath
@export var mist_position: Vector3
