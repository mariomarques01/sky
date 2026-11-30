extends Node

func _ready() -> void:
	var world := $World
	var args := OS.get_cmdline_user_args()
	if "--profile-actions" in args:
		await profile_actions(world)
		get_tree().quit()
		return
	var benchmark := "--benchmark-low" in args
	world.set_quality(0 if benchmark else 2)
	var camera := world.get_node("CameraRig") as Camera3D
	var player := world.get_node("Player") as CharacterBody3D
	if "--cascades" in args:
		await capture_cascades(world, camera, player, benchmark, "antes" if "--before" in args else "depois")
		get_tree().quit()
		return
	for shot: Array in [["inicio",-3.0,0.05],["ponte",6.4,0.08],["arco",18.1,1.52]]:
		world.get_node("CanvasLayer").pad.visible = shot[0]=="ponte"
		player.position = Vector3(shot[1],shot[2],0)
		camera.position.x = player.position.x+1.65
		camera.position.y = 2.55+player.position.y*.73
		for frame in 24: await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://docs/"+str(shot[0])+".png")
	get_tree().quit()


func capture_cascades(world: Node3D, camera: Camera3D, player: CharacterBody3D, benchmark: bool, suffix: String) -> void:
	var hud := world.get_node("CanvasLayer")
	hud.pad.show()
	camera.set_process(false)
	player.set_physics_process(false)
	for shot: Array in [
		["oeste", Vector3(131.75, 6.62, 0), Vector3(134.7, 8.65, 15.5), Vector3(134.7, 5.15, -.8)],
		["leste", Vector3(143.6, 8.9, 0), Vector3(147.0, 11.8, 12.5), Vector3(147.0, 8.8, -.6)],
	]:
		player.position = shot[1]
		if not benchmark and shot[0] == "oeste":
			camera.fov = 42.0
		else:
			camera.fov = 39.0
		camera.position = shot[2]
		camera.look_at(shot[3])
		for frame in 24:
			await get_tree().physics_frame
		if benchmark:
			var samples: Array[float] = []
			var cpu: Array[float] = []
			var gpu: Array[float] = []
			var viewport := get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(viewport, true)
			await RenderingServer.frame_post_draw
			var start := Time.get_ticks_usec()
			for frame in 75:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				samples.append((now - start) / 1000.0)
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
				start = now
			samples.sort()
			cpu.sort()
			gpu.sort()
			print("LOW ", shot[0], " frame ms ", samples[37], "/", samples[67],
				" CPU render ms ", cpu[37], " GPU render ms ", gpu[37],
				" static memory MiB ", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				" video memory MiB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
			continue
		if shot[0] == "leste":
			hud.show_checkpoint()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://docs/cascatas_%s_%s.png" % [shot[0], suffix])


func profile_actions(world: Node3D) -> void:
	world.set_quality(1)
	var player := world.get_node("Player") as CharacterBody3D
	var treasure := world.get_node("Expansion/WindWalk/WindTreasure") as Area3D
	var pole := world.get_node("Expansion/CascadeRuins/ClimbPole") as Node3D
	await draw_frames(45)

	player.position = treasure.global_position + Vector3.DOWN * .55
	player.velocity = Vector3.ZERO
	await profile_frames("tesouro", 8)
	assert(treasure.get("taken"))
	await draw_frames(22)

	player.position = Vector3(-3, .12, 0)
	player.velocity = Vector3.ZERO
	await draw_frames(45)
	Input.action_press("right")
	await draw_frames(25)
	Input.action_press("crouch")
	await profile_frames("deslizada", 14)
	assert(player.sliding)
	Input.action_release("crouch")
	Input.action_release("right")

	player.position = pole.global_position
	player.velocity = Vector3.ZERO
	player.sliding = false
	await draw_frames(45)
	Input.action_press("climb")
	await profile_frames("poste", 45)
	assert(player.pole == pole and player.position.y > pole.global_position.y + .9)
	Input.action_release("climb")

func draw_frames(count: int) -> void:
	for frame in count:
		await RenderingServer.frame_post_draw

func profile_frames(label: String, count: int) -> void:
	var samples: Array[float] = []
	var previous := Time.get_ticks_usec()
	for frame in count:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
	var first := samples[0]
	samples.sort()
	print("FRAME ", label, " primeiro ", first, " mediana ", samples[count / 2],
		" p90 ", samples[ceili(count * .9) - 1], " máximo ", samples[-1])
